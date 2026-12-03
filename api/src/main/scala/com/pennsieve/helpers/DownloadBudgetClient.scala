/*
 * Copyright 2021 University of Pennsylvania
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

package com.pennsieve.helpers

import akka.actor.ActorSystem
import akka.http.scaladsl.HttpExt
import akka.http.scaladsl.model._
import akka.http.scaladsl.model.headers.{ Authorization, OAuth2BearerToken }
import akka.pattern.after
import io.circe.Json

import scala.concurrent.duration._
import scala.concurrent.{ ExecutionContext, Future, TimeoutException }
import scala.util.control.NonFatal

sealed trait DownloadBudgetResult

object DownloadBudgetResult {

  // 204: the bytes were charged, go ahead and sign.
  case object Allowed extends DownloadBudgetResult

  // 429: a daily (user) or weekly (workspace) limit is reached. `body` is
  // download-service's JSON error, passed through to the client unchanged.
  case class LimitReached(body: String, retryAfter: Option[String])
      extends DownloadBudgetResult

  // Anything else: the check could not be made. Callers fail open.
  case class CheckFailed(reason: String) extends DownloadBudgetResult
}

/**
  * Charges bytes about to be signed for download against the download limits
  * kept by download-service (500 GB/day per user, 3 TB/week per workspace):
  *
  *   POST {download-service}/budget/charges?dataset_id={datasetNodeId}
  *
  * The call is made as the caller, with their own session token; the API
  * Gateway authorizer in front of download-service checks that they can view
  * the dataset's files.
  */
trait DownloadBudgetClient {
  def charge(
    datasetNodeId: String,
    bytes: Long,
    files: Int,
    sessionToken: String
  ): Future[DownloadBudgetResult]
}

object DownloadBudgetClient {
  // Fixed marker on the log line written whenever a check fails and the
  // download goes ahead anyway. A CloudWatch log metric filter counts it.
  val CheckFailedMarker: String = "download_budget_check_failed"
}

/**
  * @param baseUrl download-service's base URL, e.g. https://api2.pennsieve.net/downloads
  */
class DownloadBudgetClientImpl(
  httpClient: HttpExt,
  baseUrl: String,
  timeout: FiniteDuration = 3.seconds
)(implicit
  executionContext: ExecutionContext,
  system: ActorSystem
) extends DownloadBudgetClient {

  import DownloadBudgetResult._

  private val chargesUri: Uri =
    Uri(s"${baseUrl.stripSuffix("/")}/budget/charges")

  override def charge(
    datasetNodeId: String,
    bytes: Long,
    files: Int,
    sessionToken: String
  ): Future[DownloadBudgetResult] = {
    val request = HttpRequest(
      method = HttpMethods.POST,
      uri = chargesUri.withQuery(Uri.Query("dataset_id" -> datasetNodeId)),
      headers = List(Authorization(OAuth2BearerToken(sessionToken))),
      entity = HttpEntity(
        ContentTypes.`application/json`,
        Json
          .obj("bytes" -> Json.fromLong(bytes), "files" -> Json.fromInt(files))
          .noSpaces
      )
    )

    val call: Future[DownloadBudgetResult] =
      httpClient.singleRequest(request).flatMap { response =>
        response.status.intValue match {
          case 204 =>
            response.discardEntityBytes()
            Future.successful(Allowed)
          case 429 =>
            response.entity.toStrict(timeout).map { strict =>
              LimitReached(
                strict.data.utf8String,
                response.headers
                  .find(_.is("retry-after"))
                  .map(_.value)
              )
            }
          case status =>
            response.discardEntityBytes()
            Future.successful(CheckFailed(s"unexpected status $status"))
        }
      }

    val timedOut: Future[DownloadBudgetResult] =
      after(timeout, system.scheduler)(
        Future.failed(new TimeoutException(s"no response within $timeout"))
      )

    Future
      .firstCompletedOf(List(call, timedOut))
      .recover {
        case NonFatal(e) =>
          CheckFailed(s"${e.getClass.getSimpleName}: ${e.getMessage}")
      }
  }
}

/**
  * Used when no download-service URL is configured: nothing is charged.
  */
class DisabledDownloadBudgetClient extends DownloadBudgetClient {
  override def charge(
    datasetNodeId: String,
    bytes: Long,
    files: Int,
    sessionToken: String
  ): Future[DownloadBudgetResult] =
    Future.successful(DownloadBudgetResult.Allowed)
}
