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

import scala.collection.mutable.ArrayBuffer
import scala.concurrent.Future

case class DownloadBudgetCharge(
  datasetNodeId: String,
  bytes: Long,
  files: Int,
  sessionToken: String
)

/**
  * Records every charge and answers with `nextResult` (Allowed by default).
  */
class MockDownloadBudgetClient extends DownloadBudgetClient {
  val charges: ArrayBuffer[DownloadBudgetCharge] =
    ArrayBuffer.empty[DownloadBudgetCharge]

  @volatile var nextResult: () => Future[DownloadBudgetResult] =
    () => Future.successful(DownloadBudgetResult.Allowed)

  def reset(): Unit = {
    charges.clear()
    nextResult = () => Future.successful(DownloadBudgetResult.Allowed)
  }

  override def charge(
    datasetNodeId: String,
    bytes: Long,
    files: Int,
    sessionToken: String
  ): Future[DownloadBudgetResult] = {
    charges.synchronized {
      charges += DownloadBudgetCharge(datasetNodeId, bytes, files, sessionToken)
    }
    nextResult()
  }
}
