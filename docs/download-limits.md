# Download limits

The endpoints in `PackagesController` that sign S3 links for download charge
the bytes they are about to sign against download-service's limits (500 GB a
day per user, 3 TB a week per workspace) before returning any link:

- `POST /packages/download-manifest`: once, with the total size and count of
  the files that got a link (nothing is charged when that is 0)
- `GET /packages/:packageId/files/:id` (also with `short=true`)
- `GET /packages/:packageId/files/:id/presign/...`

The charge is a service call, `POST {download-service}/budget/charges`, signed
with SigV4 (service `execute-api`, us-east-1) with the api's own AWS
credentials (the ECS task role). No user token is forwarded. The body names
who is downloading what:

```json
{"userNodeId": "N:user:…", "organizationNodeId": "N:organization:…",
 "datasetNodeId": "N:dataset:…", "bytes": 123, "files": 2, "service": "pennsieve-api"}
```

`organizationNodeId` is the workspace the dataset is in (the request's
secure container organization, whose schema holds the dataset). With several
datasets in one manifest, the first one is reported.

| download-service answers | the endpoint |
| --- | --- |
| 204 | returns the links as before |
| 429 | returns 429 with download-service's JSON body and `Retry-After`, no links |
| anything else (403 = not SigV4-authorized), a timeout (3 s) or an error | returns the links (fails open) and logs an error |

## Configuration

`PENNSIEVE_DOWNLOAD_SERVICE_URL` (`pennsieve.download_service_url`): the
download-service base URL, e.g. `https://api2.pennsieve.net/downloads`. Set
from the `pennsieve-download-service-url` SSM parameter in `api/terraform`
(download-service's `api_url` output). Empty or unset turns the check off; a
warning is logged once at startup.

`api/terraform` also grants the api's task role `execute-api:Invoke` on
download-service's `budget_charges_route_arn` output, so download-service must
be applied with that output before the api.

## Alarm

Every fail-open writes one error line starting with
`download_budget_check_failed`, with the reason, user, workspace, dataset,
bytes and files. `api/terraform/cloudwatch.tf` counts these lines in the ECS
cluster's log group as `Pennsieve/API` `DownloadBudgetCheckFailures`, and
alarms when the sum over 5 minutes is above 0.
