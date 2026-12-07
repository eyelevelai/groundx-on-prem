# GroundX Helm Chart

## Installing GroundX

Instructions on how to install GroundX On-Prem can by found in the main [README.md](/README.md#installing-groundx).

## values.yaml

The following table lists the configurable parameters of the GroundX chart and their default values.

| Parameter                                   | Description                                                                     | Default                               |
|---------------------------------------------|---------------------------------------------------------------------------------|---------------------------------------|
| `groundxLicense`                            | An API key from the GroundX account you wish to associate with this deployment  | **must be set**                       |
| `namespace`                                 | The namespace where the helm charts and application will be installed           | `eyelevel`                            |
| `ingestOnly`                                | If `true`, only ingest-related pods and services will be installed              | `false`                               |
| `admin.apiKey`                              | A UUID that will be associated with the admin account in this deployment        | `00000000-0000-0000-0000-000000000000`|
| `admin.username`                            | A UUID that will be associated with the admin account in this deployment        | `00000000-0000-0000-0000-000000000000`|
| `admin.email`                               | The password associated with the admin account in this deployment               | `support@mycorp.net`                  |
| `admin.password`                            | The email associated with the admin account in this deployment                  | `password`                            |
| `cognito.mode`                              | The identity mode: `apiKeyOnly` (default, unset), `cognito`, or `local`         | unset (`apiKeyOnly`)                  |

`local` is a supported `cognito.mode` value for on-prem local password-login identity mode (see
[`docs/on-prem-identity.md`](/docs/on-prem-identity.md)); it requires a cashbot-go image that
supports it.

## Extract model request overrides

Use the existing extraction-agent model kwargs for provider request-body options:

```yaml
extract:
  agent:
    model:
      kwargs:
        extra_body:
          parallel_tool_calls: false
```

This example makes the extraction model call one tool per turn. Workflow
`requestPassthrough` values override matching `extra_body` defaults. The selected
extraction runtime image must support the option.

## Engine configuration upgrade note

For `engines.<name>`, a non-empty `service` takes precedence over legacy
`serviceType`. When `service` is omitted or empty, `serviceType` still works.
Before upgrading an environment, review engines that set both values and confirm
the selected provider is intended. `extract.agent.serviceType` is unchanged;
without an explicit extraction service, extraction inherits the default summary
engine. Check runtime-image compatibility and retain rollback settings for that
deployment.

As of GroundX 0.3.0, Gemma 4 E4B is the default model for self-hosted summaries. If you’re upgrading from Gemma 3, see the [summary model upgrade notes](/docs/upgrades.md#summary-model).
