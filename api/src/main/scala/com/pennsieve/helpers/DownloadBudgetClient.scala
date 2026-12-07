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
import akka.http.scaladsl.model.headers.RawHeader
import akka.pattern.after
import com.amazonaws.DefaultRequest
import com.amazonaws.auth.{
  AWS4Signer,
  AWSCredentialsProvider,
  DefaultAWSCredentialsProviderChain
}
import com.amazonaws.http.HttpMethodName
import io.circe.Json

import java.io.ByteArrayInputStream
import java.net.URI
import java.nio.charset.StandardCharsets
import scala.concurrent.duration._
import scala.concurrent.{ ExecutionContext, Future, TimeoutException }
import scala.jdk.CollectionConverters._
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
  * Bytes about to be signed for download by `userNodeId`, from a dataset in
  * workspace `organizationNodeId`.
  */
case class DownloadBudgetCharge(
  userNodeId: String,
  organizationNodeId: String,
  datasetNodeId: String,
  bytes: Long,
  files: Int
)

/**
  * Charges bytes about to be signed for download against the download limits
  * kept by download-service (500 GB/day per user, 3 TB/week per workspace):
  *
  *   POST {download-service}/budget/charges
  *
  * It is a service call, signed with SigV4 with the api's own AWS credentials
  * (the ECS task role). The user and workspace are in the body.
  */
trait DownloadBudgetClient {
  def charge(charge: DownloadBudgetCharge): Future[DownloadBudgetResult]
}

object DownloadBudgetClient {
  // Fixed marker on the log line written whenever a check fails and the
  // download goes ahead anyway. A CloudWatch log metric filter counts it.
  val CheckFailedMarker: String = "download_budget_check_failed"

  val ServiceName: String = "pennsieve-api"

  def body(charge: DownloadBudgetCharge): String =
    Json
      .obj(
        "userNodeId" -> Json.fromString(charge.userNodeId),
        "organizationNodeId" -> Json.fromString(charge.organizationNodeId),
        "datasetNodeId" -> Json.fromString(charge.datasetNodeId),
        "bytes" -> Json.fromLong(charge.bytes),
        "files" -> Json.fromInt(charge.files),
        "service" -> Json.fromString(ServiceName)
      )
      .noSpaces
}

/**
  * @param baseUrl download-service's base URL, e.g. https://api2.pennsieve.net/downloads
  */
class DownloadBudgetClientImpl(
  httpClient: HttpExt,
  baseUrl: String,
  timeout: FiniteDuration = 3.seconds,
  region: String = "us-east-1",
  credentialsProvider: AWSCredentialsProvider =
    DefaultAWSCredentialsProviderChain.getInstance()
)(implicit
  executionContext: ExecutionContext,
  system: ActorSystem
) extends DownloadBudgetClient {

  import DownloadBudgetResult._

  private val chargesUri: URI =
    URI.create(s"${baseUrl.stripSuffix("/")}/budget/charges")

  // akka-http sets these itself, from the URI and the entity, and drops them
  // when given as raw headers. The values it sends match the signed ones.
  private val headersSetByAkka: Set[String] = Set("host", "content-type")

  /**
    * SigV4 headers (Authorization, X-Amz-Date, X-Amz-Security-Token) for a
    * POST of `body` to the charges route, as execute-api.
    */
  private def signedHeaders(body: Array[Byte]): List[HttpHeader] = {
    val signable = new DefaultRequest[Void]("execute-api")
    signable.setHttpMethod(HttpMethodName.POST)
    signable.setEndpoint(
      new URI(
        chargesUri.getScheme,
        null,
        chargesUri.getHost,
        chargesUri.getPort,
        null,
        null,
        null
      )
    )
    signable.setResourcePath(chargesUri.getRawPath)
    signable.addHeader("Content-Type", "application/json")
    signable.setContent(new ByteArrayInputStream(body))

    val signer = new AWS4Signer()
    signer.setServiceName("execute-api")
    signer.setRegionName(region)
    signer.sign(signable, credentialsProvider.getCredentials)

    signable.getHeaders.asScala.toList
      .filterNot { case (name, _) => headersSetByAkka(name.toLowerCase) }
      .map { case (name, value) => RawHeader(name, value) }
  }

  override def charge(
    charge: DownloadBudgetCharge
  ): Future[DownloadBudgetResult] = {
    val body =
      DownloadBudgetClient.body(charge).getBytes(StandardCharsets.UTF_8)

    val call: Future[DownloadBudgetResult] = for {
      // Getting credentials can block on a refresh from the ECS endpoint.
      headers <- Future(signedHeaders(body))
      response <- httpClient.singleRequest(
        HttpRequest(
          method = HttpMethods.POST,
          uri = Uri(chargesUri.toString),
          headers = headers,
          entity = HttpEntity(ContentTypes.`application/json`, body)
        )
      )
      result <- response.status.intValue match {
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
          // A 403 means the call was not SigV4-authorized.
          response.discardEntityBytes()
          Future.successful(CheckFailed(s"unexpected status $status"))
      }
    } yield result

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
    charge: DownloadBudgetCharge
  ): Future[DownloadBudgetResult] =
    Future.successful(DownloadBudgetResult.Allowed)
}
