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

import io.circe.Json
import io.circe.parser.parse
import org.scalatest.flatspec.AnyFlatSpec
import org.scalatest.matchers.should.Matchers

class TestDownloadBudgetClient extends AnyFlatSpec with Matchers {

  "the charge body" should "name the user, workspace, dataset and service" in {
    val body = DownloadBudgetClient.body(
      DownloadBudgetCharge(
        userNodeId = "N:user:1",
        organizationNodeId = "N:organization:2",
        datasetNodeId = "N:dataset:3",
        bytes = 5000000000000L,
        files = 7
      )
    )

    parse(body) shouldBe Right(
      Json.obj(
        "userNodeId" -> Json.fromString("N:user:1"),
        "organizationNodeId" -> Json.fromString("N:organization:2"),
        "datasetNodeId" -> Json.fromString("N:dataset:3"),
        "bytes" -> Json.fromLong(5000000000000L),
        "files" -> Json.fromInt(7),
        "service" -> Json.fromString("pennsieve-api")
      )
    )
  }
}
