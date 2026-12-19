# Create role policies for ECS task role

resource "aws_iam_role_policy" "batch_iam_role_policy" {
  role   = var.ecs_task_iam_role_id
  name   = "${var.environment_name}-${var.service_name}-batch-policy-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  policy = data.aws_iam_policy_document.batch_iam_policy_document.json
}

resource "aws_iam_role_policy" "cognito_iam_role_policy" {
  role   = var.ecs_task_iam_role_id
  name   = "${var.environment_name}-${var.service_name}-cognito-policy-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  policy = data.aws_iam_policy_document.cognito_iam_policy_document.json
}

resource "aws_iam_role_policy" "kms_iam_role_policy" {
  role   = var.ecs_task_iam_role_id

  name   = "${var.environment_name}-${var.service_name}-kms-policy-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  policy = data.aws_iam_policy_document.kms_iam_policy_document.json
}

resource "aws_iam_role_policy" "s3_iam_role_policy" {
  role   = var.ecs_task_iam_role_id

  name   = "${var.environment_name}-${var.service_name}-s3-policy-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  policy = data.aws_iam_policy_document.s3_iam_policy_document.json
}

resource "aws_iam_role_policy" "ses_iam_role_policy" {
  role   = var.ecs_task_iam_role_id

  name   = "${var.environment_name}-${var.service_name}-ses-policy-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  policy = data.aws_iam_policy_document.ses_iam_policy_document.json
}

resource "aws_iam_role_policy" "sqs_iam_role_policy" {
  role   = var.ecs_task_iam_role_id

  name   = "${var.environment_name}-${var.service_name}-sqs-policy-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  policy = data.aws_iam_policy_document.sqs_iam_policy_document.json
}

resource "aws_iam_role_policy" "email_service_iam_role_policy" {
  role   = var.ecs_task_iam_role_id

  name   = "${var.environment_name}-${var.service_name}-email-service-policy-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  policy = data.aws_iam_policy_document.email_service_iam_policy_document.json
}

resource "aws_iam_role_policy" "sns_iam_role_policy" {
  role   = var.ecs_task_iam_role_id

  name   = "${var.environment_name}-${var.service_name}-sns-policy-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  policy = data.aws_iam_policy_document.sns_iam_policy_document.json
}

resource "aws_iam_role_policy" "stepfunctions_iam_role_policy" {
  role   = var.ecs_task_iam_role_id

  name   = "${var.environment_name}-${var.service_name}-stepfunctions-policy-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  policy = data.aws_iam_policy_document.stepfunctions_iam_policy_document.json
}

resource "aws_iam_role_policy" "ssm_iam_role_policy" {
  role   = var.ecs_task_iam_role_id

  name   = "${var.environment_name}-${var.service_name}-ssm-policy-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  policy = data.aws_iam_policy_document.ssm_iam_policy_document.json
}

resource "aws_iam_role_policy" "sts_iam_role_policy" {
  role   = var.ecs_task_iam_role_id

  name   = "${var.environment_name}-${var.service_name}-sts-policy-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  policy = data.aws_iam_policy_document.sts_iam_policy_document.json
}

# Policy Documents

data "aws_iam_policy_document" "batch_iam_policy_document" {
  statement {
    effect = "Allow"

    actions = [
      "batch:DescribeJobDefinitions",
      "batch:SubmitJob",
    ]

    resources = ["*"]
  }
}

data "aws_iam_policy_document" "cognito_iam_policy_document" {
  statement {
    effect = "Allow"

    actions = [
      "cognito-idp:AdminCreateUser",
      "cognito-idp:AdminGetUser",
      "cognito-idp:AdminUpdateUserAttributes",
      "cognito-idp:AdminDisableProviderForUser",
      "cognito-idp:AdminDeleteUser",
      "cognito-idp:AdminDeleteUserAttributes",
      "cognito-idp:AdminDisableUser",
      "cognito-idp:AdminSetUserPassword",
      "cognito-idp:InitiateAuth",
    ]

    resources = [
      data.terraform_remote_state.authentication_service.outputs.user_pool_arn,
      data.terraform_remote_state.authentication_service.outputs.user_pool_2_arn,
    ]
  }

  statement {
    effect = "Allow"

    actions = [
      "cognito-idp:AdminCreateUser",
      "cognito-idp:AdminDeleteUser",
      "cognito-idp:AdminSetUserPassword",
    ]

    resources = [
      data.terraform_remote_state.authentication_service.outputs.token_pool_arn,
    ]
  }
}

data "aws_iam_policy_document" "kms_iam_policy_document" {
  statement {
    effect = "Allow"

    actions = [
      "kms:CreateAlias",
      "kms:CreateKey",
      "kms:Describe*",
      "kms:Get*",
      "kms:List*",
    ]

    resources = ["*"]
  }

  statement {
    effect = "Allow"

    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey",
    ]

    resources = [
      data.terraform_remote_state.platform_infrastructure.outputs.jobs_kms_key_arn,
      data.terraform_remote_state.integration_service.outputs.integration_events_kms_key_arn
    ]
  }
}

data "aws_iam_policy_document" "s3_iam_policy_document" {
  statement {
    effect = "Allow"

    actions = [
      "s3:*",
    ]

    resources = [
      data.terraform_remote_state.platform_infrastructure.outputs.storage_bucket_arn,
      "${data.terraform_remote_state.platform_infrastructure.outputs.storage_bucket_arn}/*",
      data.terraform_remote_state.platform_infrastructure.outputs.sparc_storage_bucket_arn,
      "${data.terraform_remote_state.platform_infrastructure.outputs.sparc_storage_bucket_arn}/*",
      data.terraform_remote_state.platform_infrastructure.outputs.rejoin_storage_bucket_arn,
      "${data.terraform_remote_state.platform_infrastructure.outputs.rejoin_storage_bucket_arn}/*",
      data.terraform_remote_state.platform_infrastructure.outputs.precision_storage_bucket_arn,
      "${data.terraform_remote_state.platform_infrastructure.outputs.precision_storage_bucket_arn}/*",
      data.terraform_remote_state.platform_infrastructure.outputs.ember_pennsieve_storage_bucket_arn,
      "${data.terraform_remote_state.platform_infrastructure.outputs.ember_pennsieve_storage_bucket_arn}/*",
      data.terraform_remote_state.africa_south_region.outputs.af_south_s3_storage_bucket_arn,
      "${data.terraform_remote_state.africa_south_region.outputs.af_south_s3_storage_bucket_arn}/*",
      data.terraform_remote_state.platform_infrastructure.outputs.uploads_bucket_arn,
      "${data.terraform_remote_state.platform_infrastructure.outputs.uploads_bucket_arn}/*",
      data.terraform_remote_state.platform_infrastructure.outputs.dataset_assets_bucket_arn,
      "${data.terraform_remote_state.platform_infrastructure.outputs.dataset_assets_bucket_arn}/*",
    ]
  }

  statement {
    effect = "Allow"

    actions = [
      "s3:List*",
    ]

    resources = [
      "*",
    ]
  }

  statement {
    sid = "CrossAccountReadPermissions"
    effect = "Allow"

    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion"
    ]

    resources = [
      data.terraform_remote_state.platform_infrastructure.outputs.awsod_sparc_publish50_bucket_arn,
      "${data.terraform_remote_state.platform_infrastructure.outputs.awsod_sparc_publish50_bucket_arn}/*",
      data.terraform_remote_state.platform_infrastructure.outputs.awsod_edots_publish50_bucket_arn,
      "${data.terraform_remote_state.platform_infrastructure.outputs.awsod_edots_publish50_bucket_arn}/*",
    ]
  }

}

data "aws_iam_policy_document" "ses_iam_policy_document" {
  statement {
    effect = "Allow"

    actions = [
      "ses:SendEmail",
      "ses:SendRawEmail",
    ]

    resources = ["*"]
  }
}

// Allow API to enqueue email requests on the email-service send queue (and use its KMS key)
data "aws_iam_policy_document" "email_service_iam_policy_document" {
  # Enqueue email requests on the email-service send queue.
  statement {
    sid    = "EmailServiceSQSPermissions"
    effect = "Allow"
    actions = [
      "sqs:SendMessage",
      "sqs:GetQueueAttributes",
    ]
    resources = [data.terraform_remote_state.email_service.outputs.email_service_queue_arn]
  }

  # The send queue is KMS-encrypted; sending requires use of its key.
  statement {
    sid    = "EmailServiceKMSPermissions"
    effect = "Allow"
    actions = [
      "kms:GenerateDataKey",
      "kms:Decrypt",
    ]
    resources = [data.terraform_remote_state.email_service.outputs.email_service_queue_kms_key_arn]
  }
}

data "aws_iam_policy_document" "sqs_iam_policy_document" {
  statement {
    effect  = "Allow"
    actions = ["sqs:*"]

    resources = [
      data.terraform_remote_state.platform_infrastructure.outputs.jobs_queue_arn,
      data.terraform_remote_state.platform_infrastructure.outputs.jobs_queue_v2_arn,
    ]
  }
}

// Allow API to publish messages to Events SNS Topic
data "aws_iam_policy_document" "sns_iam_policy_document" {
  statement {
    effect  = "Allow"
    actions = ["sns:*"]

    resources = [
      data.terraform_remote_state.integration_service.outputs.sns_topic_arn
    ]
  }
}

// Allow API to start the publish-storage-sync restore state machine as part
// of unpublish (accept(removal), including retries -- see the removal/complete
// callback for the resulting completion signal).
data "aws_iam_policy_document" "stepfunctions_iam_policy_document" {
  statement {
    effect  = "Allow"
    actions = ["states:StartExecution"]

    resources = [
      data.terraform_remote_state.publish_storage_sync.outputs.publish_storage_sync_restore_state_machine_arn
    ]
  }
}

data "aws_iam_policy_document" "ssm_iam_policy_document" {
  statement {
    effect = "Allow"

    actions = [
      "ssm:GetParameter",
      "ssm:GetParameters",
      "ssm:GetParametersByPath",
    ]

    resources = ["arn:aws:ssm:${data.aws_region.current_region.name}:${data.aws_caller_identity.current.account_id}:parameter/${var.environment_name}/${var.service_name}/*"]
  }

  statement {
    effect    = "Allow"
    actions   = ["kms:Decrypt"]
    resources = ["arn:aws:kms:${data.aws_region.current_region.name}:${data.aws_caller_identity.current.account_id}:key/alias/aws/ssm"]
  }

  statement {
    effect    = "Allow"
    actions   = ["secretsmanager:ListSecrets"]
    resources = ["*"]
  }

  statement {
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = ["arn:aws:secretsmanager:::secret/${var.environment_name}/${var.service_name}/*"]
  }
}

data "aws_iam_policy_document" "sts_iam_policy_document" {
  statement {
    effect    = "Allow"
    actions   = ["sts:AssumeRole"]
    resources = [aws_iam_role.uploader_iam_role.arn]
  }

  statement {
    effect    = "Allow"
    actions   = ["sts:GetFederationToken"]
    resources = ["*"]
  }

  # Allow assuming cross-account roles for external publish buckets
  # - sparc_bucket_role_arn: SPARC account buckets
  # - rejoin_bucket_role_arn: RE-JOIN and PRECISION account buckets (same account)
  statement {
    sid       = "AssumeExternalPublishBucketRoles"
    effect    = "Allow"
    actions   = ["sts:AssumeRole"]
    resources = [
      data.terraform_remote_state.platform_infrastructure.outputs.sparc_bucket_role_arn,
      data.terraform_remote_state.platform_infrastructure.outputs.rejoin_bucket_role_arn,
    ]
  }
}

# Create uploader role / policy for doling out STS tokens to clients uploading files.

resource "aws_iam_role" "uploader_iam_role" {
  name               = "${var.environment_name}-${var.service_name}-uploader-role-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  assume_role_policy = data.aws_iam_policy_document.uploader_iam_role_policy_document.json
}

resource "aws_iam_policy" "uploader_iam_policy" {
  name   = "${var.environment_name}-${var.service_name}-uploader-policy-${data.terraform_remote_state.region.outputs.aws_region_shortname}"
  path   = "/service/"
  policy = data.aws_iam_policy_document.uploader_iam_policy_document.json
}

resource "aws_iam_role_policy_attachment" "uploader_iam_role_policy_attachment" {
  role       = aws_iam_role.uploader_iam_role.id
  policy_arn = aws_iam_policy.uploader_iam_policy.arn
}

data "aws_iam_policy_document" "uploader_iam_policy_document" {
  statement {
    effect = "Allow"

    actions = [
      "s3:ListBucket",
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
    ]

    resources = [
      data.terraform_remote_state.platform_infrastructure.outputs.uploads_bucket_arn,
      "${data.terraform_remote_state.platform_infrastructure.outputs.uploads_bucket_arn}/*",
    ]
  }
}

data "aws_iam_policy_document" "uploader_iam_role_policy_document" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = [var.ecs_task_iam_role_arn]
    }
  }
}

resource "aws_iam_role_policy_attachment" "storage_bucket_read" {
  role       = var.ecs_task_iam_role_id
  policy_arn = data.terraform_remote_state.account_service.outputs.storage_read_policy_arn
}

resource "aws_iam_role_policy_attachment" "storage_bucket_write" {
  role       = var.ecs_task_iam_role_id
  policy_arn = data.terraform_remote_state.account_service.outputs.storage_write_policy_arn
}
