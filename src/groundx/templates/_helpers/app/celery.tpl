{{- define "groundx.celery.process.services" -}}
{{- $svcs := dict -}}
{{- $services := list
  "extract.agent"
  "extract.download"
  "extract.save"
  "layout.correct"
  "layout.map"
  "layout.ocr"
  "layout.process"
  "layout.save"
  "workspace.cleanup"
  "workspace.command"
  "workspace.provision"
  "workspace.publish"
  "workspace.workspace"
-}}
{{- range $svc := $services }}
  {{- $tpl := printf "groundx.%s.create" $svc -}}
  {{- $il := include $tpl $ -}}
  {{- if eq $il "true" -}}
    {{- $_ := set $svcs $svc $svc -}}
  {{- end -}}
{{- end }}
{{- $svcs | toYaml -}}
{{- end }}

{{- define "groundx.celery.options" -}}
{{- $ty := include "groundx.cache.type" . -}}
{{- if eq $ty "valkey" -}}
 --without-gossip --without-mingle --without-heartbeat
{{- else -}}
{{- end -}}
{{- end }}

{{- define "groundx.celery.env" -}}
{{- $ty := include "groundx.cache.type" . -}}
{{- if eq $ty "valkey" -}}
,CELERY_WORKER_ENABLE_REMOTE_CONTROL="false",CELERY_WORKER_SEND_TASK_EVENTS="false",CELERY_TASK_SEND_SENT_EVENT="false"
{{- else -}}
{{- end -}}
{{- end }}

{{/* Queue and result URLs fall back independently to the service's existing cache. */}}
{{- define "groundx.celery.url" -}}
{{- $settings := get .root.Values .service | default dict -}}
{{- with get $settings .field -}}
{{ . }}
{{- else -}}
{{- $cache := ternary "groundx.ranker.cache" "groundx.cache" (eq $.service "ranker") -}}
{{- printf "%s://%s%s:%v/0" (include (printf "%s.scheme" $cache) $.root) (include (printf "%s.userinfo" $cache) $.root) (include (printf "%s.addr" $cache) $.root) (include (printf "%s.port" $cache) $.root) -}}
{{- end -}}
{{- end }}

{{/* Workspace also accepts other broker transports and failover lists. */}}
{{- define "groundx.celery.redisBroker" -}}
{{- $url := .celeryBrokerUrl | default "" -}}
{{- if regexMatch "^rediss?://[^;]+$" $url -}}{{ $url }}{{- end -}}
{{- end }}

{{- define "groundx.celery.waitForCache" -}}
{{- $service := get .root.Values (first (splitList "." .entry)) | default dict -}}
{{- with (include "groundx.celery.redisBroker" $service) -}}
{{- $endpoint := urlParse . -}}
{{- $port := trimPrefix ":" (regexFind ":[0-9]+$" $endpoint.host) | default "6379" -}}
{{- list "sh" "-c" "until nc -z \"$1\" \"$2\"; do echo waiting for cache; sleep 2; done" "--" $endpoint.hostname $port | toJson -}}
{{- else -}}
['sh', '-c', "until nc -z {{ .addr }} {{ .port }}; do echo waiting for cache; sleep 2; done"]
{{- end -}}
{{- end }}
