# The Step Functions run definition for the orcavault runner. Each run crawls the CDC, builds
# the dbt project, unloads the schema if the build applied its models, and sends the run event,
# or does only the steps its input lists.

locals {
  run_timeout_seconds    = var.run_timeout_hours * 3600
  unload_timeout_seconds = var.unload_timeout_minutes * 60
  crawl_max_wait_ms      = var.crawl_max_wait_minutes * 60000
  unload_max_wait_ms     = var.unload_max_wait_minutes * 60000

  # The Glue job run states that may still be reading the unload's files.
  glue_job_running_states = ["STARTING", "RUNNING", "STOPPING", "WAITING"]

  # This defines the steps that a run can do in the required order.
  steps = ["crawl", "dbt"]

  # Warning is a successful outcome because models were still applied correctly.
  succeeded_outcomes = ["succeeded", "warned"]

  # The event detail used if the runner didn't write one.
  empty_event_detail = {
    modelsSucceeded = 0
    modelsFailed    = 0
    modelsSkipped   = 0
    testsPassed     = 0
    testsWarned     = 0
    testsFailed     = 0
    failedNodes     = ""
    warnedNodes     = ""
    unloadOutcome   = "not_run"
  }

  run_in_progress_detail = merge(local.empty_event_detail, {
    outcome = "skipped"
    error   = "An earlier OrcaVault run or a dbt task was still going, so this run didn't start"
  })

  # Running dbt tasks plus earlier running executions, so of two that check at once, one runs.
  # StartDate has whole seconds, so times are compared in seconds, with the ARN as the tie-break.
  runs_in_progress = replace(trimspace(<<-EOT
    {% (
      $me := $states.context.Execution.Id;
      $started := $floor($toMillis($states.context.Execution.StartTime) / 1000);
      $states.input + $count($states.result.Executions[
        ExecutionArn != $me and (
          $floor($toMillis(StartDate) / 1000) < $started or
          ($floor($toMillis(StartDate) / 1000) = $started and ExecutionArn < $me)
        )
      ])
    ) %}
  EOT
  ), "\n", " ")

  # Null without unload.glue_job_name.
  glue_job_still_running_detail = local.wait_for_glue_job ? merge(local.empty_event_detail, {
    outcome = "error"
    error   = "The Glue job ${local.glue_job_name} was still running after ${var.unload_max_wait_minutes} minutes, so the unload didn't start"
  }) : null

  glue_job_unchecked_detail = local.wait_for_glue_job ? merge(local.empty_event_detail, {
    outcome = "error"
    error   = "The Glue job ${local.glue_job_name} couldn't be checked, so the unload didn't start. Check the execution for details"
  }) : null

  no_event_detail = merge(local.empty_event_detail, {
    outcome = "error"
    error   = "The runner wrote no event. The task may have failed to start, or been killed. Check the execution for details"
  })

  no_unload_event_detail = merge(local.empty_event_detail, {
    outcome = "error"
    error   = "The unload wrote no event. The task may have failed to start, or been killed. Check the execution for details"
  })

  # Adds unloadOutcome to the run's detail. A failed unload becomes the run's outcome. Joined onto
  # one line for the definition.
  with_unload_outcome = replace(trimspace(<<-EOT
    {% $unloadDetail.outcome = 'succeeded'
      ? $merge([$detail, {'unloadOutcome': 'succeeded'}])
      : $merge([$detail, {
          'outcome': $unloadDetail.outcome,
          'error': $unloadDetail.error,
          'failedNodes': $unloadDetail.failedNodes,
          'unloadOutcome': 'failed'
        }]) %}
  EOT
  ), "\n", " ")

  # The run's detail, i.e. the runner's event or one of the above, and the fields every run
  # event has.
  event_detail = "{% $merge([$detail, $states.input]) %}"

  retry_api_errors = {
    ErrorEquals     = ["States.ALL"]
    IntervalSeconds = 10
    MaxAttempts     = 3
    BackoffRate     = 2
  }

  # RunDbt and RunUnload both run the dbt task.
  run_task_arguments = {
    Cluster        = aws_ecs_cluster.this.arn
    TaskDefinition = aws_ecs_task_definition.dbt.arn
    LaunchType     = "FARGATE"
    NetworkConfiguration = {
      AwsvpcConfiguration = {
        Subnets        = data.aws_subnets.uom_private_subnets_ids.ids
        SecurityGroups = [data.aws_security_group.uom_primary_sg.id]
        AssignPublicIp = "DISABLED"
      }
    }
  }

  # Only failures to start the task are retried, such as throttling or no Fargate capacity.
  retry_task_start = {
    ErrorEquals     = ["ECS.AmazonECSException", "AmazonECS.Unknown"]
    IntervalSeconds = 60
    MaxAttempts     = 3
    BackoffRate     = 2
  }

  # A failed .sync step's task, from its error, to link its logs.
  failed_task_arn = trimspace(<<-EOT
    {% ($task := $match($states.errorOutput.Cause, /"TaskArn"\s*:\s*"([^"]+)"/, 1); $task ? $task[0].groups[0] : null) %}
  EOT
  )

  read_event_retry = [
    # A timed out task is stopped without waiting, which means the runner can take up to the
    # container's stopTimeout to write its event.
    {
      ErrorEquals     = ["S3.NoSuchKeyException"]
      IntervalSeconds = 30
      MaxAttempts     = 5
      BackoffRate     = 1
    },
    {
      ErrorEquals     = ["States.ALL"]
      IntervalSeconds = 5
      MaxAttempts     = 3
      BackoffRate     = 2
    },
  ]
}

resource "aws_cloudwatch_log_group" "states" {
  name              = "/aws/vendedlogs/states/${local.name_prefix}"
  retention_in_days = 90
}

resource "aws_sfn_state_machine" "run" {
  name     = local.name_prefix
  role_arn = aws_iam_role.states.arn
  type     = "STANDARD"

  # Only errors are logged, without the execution's data, which its history has.
  logging_configuration {
    log_destination        = "${aws_cloudwatch_log_group.states.arn}:*"
    include_execution_data = false
    level                  = "ERROR"
  }

  definition = jsonencode({
    Comment       = "Crawls the CDC, runs the OrcaVault dbt project on Redshift Serverless, then unloads the schema."
    QueryLanguage = "JSONata"
    StartAt       = "ReadSteps"

    States = merge({
      ReadSteps = {
        Type    = "Pass"
        Comment = "The steps to run."
        Assign = {
          steps           = "{% $exists($states.input.steps) ? $states.input.steps : ${jsonencode(local.steps)} %}"
          crawlIncomplete = ""
        }
        Next = "ShouldCrawl"
      }

      ShouldCrawl = {
        Type = "Choice"
        Choices = [
          {
            Condition = "{% $count($steps[$not($ in ${jsonencode(local.steps)})]) > 0 %}"
            Next      = "UnknownStep"
          },
          {
            Condition = "{% 'crawl' in $steps %}"
            Next      = "CrawlCdc"
          },
        ]
        Default = "ShouldRunDbt"
      }

      UnknownStep = {
        Type  = "Fail"
        Error = "error"
        Cause = "Invalid steps specified."
      }

      # The crawls add the CDC's new partitions before dbt reads them. A crawl that fails, or
      # is still running after crawl_max_wait_minutes, doesn't stop the run.
      CrawlCdc = {
        Type  = "Map"
        Items = var.cdc_crawler_names
        ItemProcessor = {
          StartAt = "StartCrawler"
          States = {
            StartCrawler = {
              Type      = "Task"
              Resource  = "arn:aws:states:::aws-sdk:glue:startCrawler"
              Arguments = { Name = "{% $states.input %}" }
              Assign    = { crawler = "{% $states.input %}" }
              Retry = [
                # Retries come before the Catch, so without this the retrier for every error
                # would retry a crawl that is already running.
                {
                  ErrorEquals = ["Glue.CrawlerRunningException"]
                  MaxAttempts = 0
                },
                local.retry_api_errors,
              ]
              Catch = [
                # Another crawl is running so this waits here.
                {
                  ErrorEquals = ["Glue.CrawlerRunningException"]
                  Assign      = { crawler = "{% $states.input %}" }
                  Next        = "WaitForCrawl"
                },
                {
                  ErrorEquals = ["States.ALL"]
                  Assign      = { crawler = "{% $states.input %}" }
                  Next        = "NotStarted"
                },
              ]
              Next = "WaitForCrawl"
            }

            WaitForCrawl = {
              Type    = "Wait"
              Seconds = 60
              Next    = "GetCrawler"
            }

            GetCrawler = {
              Type      = "Task"
              Resource  = "arn:aws:states:::aws-sdk:glue:getCrawler"
              Arguments = { Name = "{% $crawler %}" }
              Output    = "{% {'state': $states.result.Crawler.State, 'lastCrawl': $states.result.Crawler.LastCrawl.Status} %}"
              Retry     = [local.retry_api_errors]
              Catch = [
                {
                  ErrorEquals = ["States.ALL"]
                  Next        = "NotChecked"
                }
              ]
              Next = "IsCrawlDone"
            }

            # The crawls are the first step, so the time since the execution started is how
            # long it has waited.
            IsCrawlDone = {
              Type = "Choice"
              Choices = [
                {
                  Condition = "{% $states.input.state = 'READY' and $states.input.lastCrawl = 'SUCCEEDED' %}"
                  Next      = "Crawled"
                },
                {
                  Condition = "{% $states.input.state = 'READY' %}"
                  Next      = "CrawlFailed"
                },
                {
                  Condition = "{% $millis() - $toMillis($states.context.Execution.StartTime) > ${local.crawl_max_wait_ms} %}"
                  Next      = "StillRunning"
                },
              ]
              Default = "WaitForCrawl"
            }

            Crawled = {
              Type   = "Succeed"
              Output = ""
            }

            # The last crawl's status is FAILED or CANCELLED.
            CrawlFailed = {
              Type   = "Succeed"
              Output = "{% $crawler & ' (' & ($exists($states.input.lastCrawl) ? $lowercase($states.input.lastCrawl) : 'not crawled') & ')' %}"
            }

            StillRunning = {
              Type   = "Succeed"
              Output = "{% $crawler & ' (still running)' %}"
            }

            NotStarted = {
              Type   = "Succeed"
              Output = "{% $crawler & ' (not started)' %}"
            }

            NotChecked = {
              Type   = "Succeed"
              Output = "{% $crawler & ' (not checked)' %}"
            }
          }
        }
        # A filter that matches nothing is undefined, which $append turns into an empty list.
        Assign = { crawlIncomplete = "{% $join($append([], $states.result[$ != '']), ', ') %}" }
        Output = {}
        Next   = "ShouldRunDbt"
      }

      ShouldRunDbt = {
        Type = "Choice"
        Choices = [
          {
            Condition = "{% 'dbt' in $steps %}"
            Next      = "CheckNoRunInProgress"
          }
        ]
        Default = "NoDbtStep"
      }

      # Without the dbt step there is no run event to report the crawls, so the execution fails
      # if one didn't finish.
      NoDbtStep = {
        Type    = "Choice"
        Comment = "dbt isn't one of the steps, so the execution ends without a run or its event."
        Choices = [
          {
            Condition = "{% $crawlIncomplete != '' %}"
            Next      = "CrawlIncomplete"
          }
        ]
        Default = "NoRun"
      }

      CrawlIncomplete = {
        Type  = "Fail"
        Error = "crawlIncomplete"
        Cause = "{% 'These crawls did not finish: ' & $crawlIncomplete %}"
      }

      NoRun = {
        Type = "Succeed"
      }

      # Overlapping runs are not safe so ensure that there is no concurrent executions. This
      # counts dbt tasks, including any started by debug_command.
      CheckNoRunInProgress = {
        Type     = "Task"
        Resource = "arn:aws:states:::aws-sdk:ecs:listTasks"
        Arguments = {
          Cluster       = aws_ecs_cluster.this.arn
          Family        = aws_ecs_task_definition.dbt.family
          DesiredStatus = "RUNNING"
        }
        Output = "{% $count($states.result.TaskArns) %}"
        Retry  = [local.retry_api_errors]
        Next   = "CheckNoEarlierRun"
      }

      # An execution has no task between its dbt and unload tasks, so executions count too.
      CheckNoEarlierRun = {
        Type     = "Task"
        Resource = "arn:aws:states:::aws-sdk:sfn:listExecutions"
        Arguments = {
          StateMachineArn = "{% $states.context.StateMachine.Id %}"
          StatusFilter    = "RUNNING"
        }
        Output = local.runs_in_progress
        Retry  = [local.retry_api_errors]
        Next   = "IsRunInProgress"
      }

      IsRunInProgress = {
        Type = "Choice"
        Choices = [
          {
            Condition = "{% $states.input > 0 %}"
            Next      = "RunInProgress"
          }
        ]
        Default = "RunDbt"
      }

      RunInProgress = {
        Type    = "Pass"
        Comment = "An earlier OrcaVault run or a dbt task is still going, so this run doesn't start."
        Assign  = { detail = local.run_in_progress_detail, taskArn = null }
        Next    = "AddRunFields"
      }

      # The .sync integration waits for the task to stop, and fails this state
      # if the runner exits non-zero.
      RunDbt = {
        Type           = "Task"
        Resource       = "arn:aws:states:::ecs:runTask.sync"
        TimeoutSeconds = local.run_timeout_seconds
        Arguments = merge(local.run_task_arguments, {
          Overrides = {
            ContainerOverrides = [
              {
                Name = local.container_name
                # steps is for the state machine, not the runner, which only takes args.
                Environment = [
                  { Name = "ORCAVAULT_RUN_ID", Value = "{% $states.context.Execution.Name %}" },
                  { Name = "ORCAVAULT_RUN_REQUEST", Value = "{% $string($states.context.Execution.Input ~> |$|{}, ['steps']|) %}" },
                ]
              }
            ]
          }
        })
        Retry  = [local.retry_task_start]
        Assign = { taskArn = "{% $states.result.TaskArn %}" }
        Catch = [
          {
            ErrorEquals = ["States.ALL"]
            Assign      = { taskArn = local.failed_task_arn }
            Next        = "ReadEvent"
          }
        ]
        Next = "ReadEvent"
      }

      ReadEvent = {
        Type     = "Task"
        Resource = "arn:aws:states:::aws-sdk:s3:getObject"
        Arguments = {
          Bucket = data.aws_s3_bucket.results.bucket
          Key    = "{% '${local.results_prefix}' & $states.context.Execution.Name & '/event.json' %}"
        }
        Assign = { detail = "{% $parse($states.result.Body) %}" }
        Output = {}
        Retry  = local.read_event_retry
        Catch = [
          {
            ErrorEquals = ["States.ALL"]
            Assign      = { detail = local.no_event_detail }
            Next        = "AddRunFields"
          }
        ]
        Next = "ShouldUnload"
      }

      # Only after a run that applied its models, in an environment with an unload. A test-only
      # run builds nothing, so it doesn't unload.
      ShouldUnload = {
        Type = "Choice"
        Choices = [
          {
            Condition = "{% ${local.unload_enabled} and $detail.outcome in ${jsonencode(local.succeeded_outcomes)} and $detail.modelsSucceeded > 0 %}"
            Next      = local.wait_for_glue_job ? "StartGlueJobWait" : "RunUnload"
          }
        ]
        Default = "AddRunFields"
      }
      }, {
      # Only with unload.glue_job_name: the unload waits while that job runs, so it doesn't replace
      # files the job is importing, or send an event that the job's busy workflow would drop.
      for name, state in {
        StartGlueJobWait = {
          Type    = "Pass"
          Comment = "Waits while the Glue job that reads the unload is running."
          Assign  = { glueJobWaitStart = "{% $millis() %}" }
          Next    = "CheckGlueJob"
        }

        # The job's runs rather than its workflow's, so a run started by hand counts too.
        CheckGlueJob = {
          Type      = "Task"
          Resource  = "arn:aws:states:::aws-sdk:glue:getJobRuns"
          Arguments = { JobName = local.glue_job_name, MaxResults = 10 }
          Output    = "{% $count($states.result.JobRuns[JobRunState in ${jsonencode(local.glue_job_running_states)}]) %}"
          Retry     = [local.retry_api_errors]
          Catch = [
            {
              ErrorEquals = ["States.ALL"]
              Assign      = { unloadDetail = local.glue_job_unchecked_detail, unloadTaskArn = null }
              Next        = "AddUnloadOutcome"
            }
          ]
          Next = "IsGlueJobRunning"
        }

        IsGlueJobRunning = {
          Type = "Choice"
          Choices = [
            {
              Condition = "{% $states.input = 0 %}"
              Next      = "RunUnload"
            },
            {
              Condition = "{% $millis() - $glueJobWaitStart > ${local.unload_max_wait_ms} %}"
              Next      = "GlueJobStillRunning"
            },
          ]
          Default = "WaitForGlueJob"
        }

        WaitForGlueJob = {
          Type    = "Wait"
          Seconds = 60
          Next    = "CheckGlueJob"
        }

        GlueJobStillRunning = {
          Type   = "Pass"
          Assign = { unloadDetail = local.glue_job_still_running_detail, unloadTaskArn = null }
          Next   = "AddUnloadOutcome"
        }
      } : name => state if local.wait_for_glue_job
      }, {

      # The dbt task again, as the runner's unload step, see docker/runner/orcavault_runner/unload.py.
      RunUnload = {
        Type           = "Task"
        Resource       = "arn:aws:states:::ecs:runTask.sync"
        TimeoutSeconds = local.unload_timeout_seconds
        Arguments = merge(local.run_task_arguments, {
          Overrides = {
            ContainerOverrides = [
              {
                Name = local.container_name
                Environment = [
                  { Name = "ORCAVAULT_RUN_ID", Value = "{% $states.context.Execution.Name %}" },
                  { Name = "ORCAVAULT_RUN_STEP", Value = "unload" },
                ]
              }
            ]
          }
        })
        Retry  = [local.retry_task_start]
        Assign = { unloadTaskArn = "{% $states.result.TaskArn %}" }
        Catch = [
          {
            ErrorEquals = ["States.ALL"]
            Assign      = { unloadTaskArn = local.failed_task_arn }
            Next        = "ReadUnloadEvent"
          }
        ]
        Next = "ReadUnloadEvent"
      }

      ReadUnloadEvent = {
        Type     = "Task"
        Resource = "arn:aws:states:::aws-sdk:s3:getObject"
        Arguments = {
          Bucket = data.aws_s3_bucket.results.bucket
          Key    = "{% '${local.results_prefix}' & $states.context.Execution.Name & '/unload/event.json' %}"
        }
        Assign = { unloadDetail = "{% $parse($states.result.Body) %}" }
        Output = {}
        Retry  = local.read_event_retry
        Catch = [
          {
            ErrorEquals = ["States.ALL"]
            Assign      = { unloadDetail = local.no_unload_event_detail }
            Next        = "AddUnloadOutcome"
          }
        ]
        Next = "AddUnloadOutcome"
      }

      # The logs are the dbt task's, unless the unload didn't succeed.
      AddUnloadOutcome = {
        Type    = "Pass"
        Comment = "Adds how the unload went to the run's detail."
        Assign = {
          detail  = local.with_unload_outcome
          taskArn = "{% $unloadDetail.outcome = 'succeeded' ? $taskArn : $unloadTaskArn %}"
        }
        Next = "AddRunFields"
      }

      AddRunFields = {
        Type    = "Pass"
        Comment = "The fields of a run event."
        Output = {
          environment     = var.environment
          orcavaultRef    = var.orcavault_release_ref
          runId           = "{% $states.context.Execution.Name %}"
          durationMinutes = "{% $round(($millis() - $toMillis($states.context.Execution.StartTime)) / 60000) %}"
          logsUrl         = "{% $taskArn ? '${local.logs_url_prefix}' & $split($taskArn, '/')[-1] : null %}"
          executionUrl    = "{% '${local.execution_url_prefix}' & $states.context.Execution.Id %}"
          crawlIncomplete = "{% $crawlIncomplete %}"
        }
        Next = "SendEvent"
      }

      SendEvent = {
        Type     = "Task"
        Resource = "arn:aws:states:::events:putEvents"
        Arguments = {
          Entries = [
            {
              EventBusName = "default"
              Source       = local.event_source
              DetailType   = local.event_detail_type
              Detail       = local.event_detail
            }
          ]
        }
        # A succeeded execution output is the event detail.
        Output = local.event_detail
        Retry  = [local.retry_api_errors]
        Next   = "Finish"
      }

      Finish = {
        Type = "Choice"
        Choices = [
          {
            Condition = "{% $detail.outcome in ${jsonencode(local.succeeded_outcomes)} %}"
            Next      = "Succeeded"
          }
        ]
        Default = "Failed"
      }

      Succeeded = {
        Type = "Succeed"
      }

      Failed = {
        Type  = "Fail"
        Error = "{% $detail.outcome %}"
        Cause = "{% $detail.error ? $detail.error : 'The run ended with ' & $detail.outcome & ': ' & $detail.failedNodes %}"
      }
    })
  })

  # Creating the state machine checks that the role can deliver its logs.
  depends_on = [aws_iam_role_policy.states]
}

resource "aws_scheduler_schedule" "daily" {
  name       = "${local.name_prefix}-daily"
  group_name = "default"
  state      = var.schedule_enabled ? "ENABLED" : "DISABLED"

  schedule_expression          = var.schedule_expression
  schedule_expression_timezone = var.schedule_timezone

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = aws_sfn_state_machine.run.arn
    role_arn = aws_iam_role.scheduler.arn
    input    = jsonencode({})

    # Retries starting the execution, not the run itself.
    retry_policy {
      maximum_event_age_in_seconds = 3600
      maximum_retry_attempts       = 5
    }
  }
}
