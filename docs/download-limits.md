# Download limits

The endpoints in `PackagesController` that sign S3 links for download charge
the bytes they are about to sign against download-service's limits (500 GB a
day per user, 3 TB a week per workspace) before returning any link:

- `POST /packages/download-manifest`: once, with the total size and count of
  the files that got a link (nothing is charged when that is 0)
- `GET /packages/:packageId/files/:id` (also with `short=true`)
- `GET /packages/:packageId/files/:id/presign/...`

The charge is `POST {download-service}/budget/charges?dataset_id={datasetNodeId}`
with `{"bytes": N, "files": N}`, made as the caller with their own session token.

| download-service answers | the endpoint |
| --- | --- |
| 204 | returns the links as before |
| 429 | returns 429 with download-service's JSON body and `Retry-After`, no links |
| anything else, a timeout (3 s) or no caller token | returns the links (fails open) and logs an error |

## Configuration

`PENNSIEVE_DOWNLOAD_SERVICE_URL` (`pennsieve.download_service_url`): the
download-service base URL, e.g. `https://api2.pennsieve.net/downloads`. Set
from the `pennsieve-download-service-url` SSM parameter in `api/terraform`.
Empty or unset turns the check off; a warning is logged once at startup.

## Caller token

The gateway replaces the `Authorization` header with its internal JWT, which
download-service does not accept. The caller's own token is taken from, in
order: the `X-Original-Authorization` header (`Bearer <token>`), the
`session`, `access_token` or `api_key` query parameter (the web app sends
`api_key`), or the `X-SESSION-ID` header. Clients that send only an
`Authorization` header (the Python client, scripts) need the gateway to set
`X-Original-Authorization`:

```nginx
# gateway templates/auth_settings.conf.tmpl
proxy_set_header X-Original-Authorization $auth_token;
```

Until it does, their downloads fail open with `reason=[no caller session token]`.

## Alarm

Every fail-open writes one error line starting with
`download_budget_check_failed`, with the reason, user, dataset, bytes and
files (never the token). Count it with a CloudWatch log metric filter on the
api's log group, filter pattern `"download_budget_check_failed"`, and alarm on
the metric.
