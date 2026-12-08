{{- define "groundx.ranker.serviceName" -}}
{{- $in := .Values.ranker | default dict -}}
{{ dig "serviceName" "ranker" $in }}
{{- end }}

{{- define "groundx.ranker.cache.existing" -}}
{{- $b := .Values.ranker | default dict -}}
{{- $in := dig "cache" dict $b -}}
{{- if not (empty (dig "addr" "" $in)) -}}true{{- else -}}false{{- end -}}
{{- end }}

{{- define "groundx.ranker.cache.field" -}}
{{- $ranker := .root.Values.ranker | default dict -}}
{{- with (include "groundx.cache.external" (list $ranker.cache) | fromYaml) -}}
{{ get . $.field }}
{{- else -}}
{{ include (printf "groundx.cache.%s" .field) .root }}
{{- end -}}
{{- end }}

{{- define "groundx.ranker.cache.addr" -}}
{{ include "groundx.ranker.cache.field" (dict "root" . "field" "addr") }}
{{- end }}

{{- define "groundx.ranker.cache.port" -}}
{{ include "groundx.ranker.cache.field" (dict "root" . "field" "port") }}
{{- end }}

{{- define "groundx.ranker.cache.ssl" -}}
{{ include "groundx.ranker.cache.field" (dict "root" . "field" "ssl") }}
{{- end }}

{{- define "groundx.ranker.cache.isCluster" -}}
{{ include "groundx.ranker.cache.field" (dict "root" . "field" "isCluster") }}
{{- end }}

{{- define "groundx.ranker.cache.notCluster" -}}
{{- $ic := include "groundx.ranker.cache.isCluster" . | trim | lower -}}
{{- if eq $ic "true" -}}false{{- else -}}true{{- end -}}
{{- end }}

{{- define "groundx.ranker.cache.scheme" -}}
{{- $ssl := include "groundx.ranker.cache.ssl" . | trim | lower -}}
{{- if eq $ssl "true" -}}rediss{{- else -}}redis{{- end -}}
{{- end }}

{{- define "groundx.ranker.cache.type" -}}
{{ include "groundx.ranker.cache.field" (dict "root" . "field" "type") }}
{{- end }}

{{- define "groundx.ranker.cache.password" -}}
{{ include "groundx.ranker.cache.field" (dict "root" . "field" "password") }}
{{- end }}

{{- define "groundx.ranker.cache.username" -}}
{{ include "groundx.ranker.cache.field" (dict "root" . "field" "username") }}
{{- end }}

{{- define "groundx.ranker.cache.userinfo" -}}
{{- $p := include "groundx.ranker.cache.password" . -}}
{{- $u := include "groundx.ranker.cache.username" . -}}
{{- if eq $p "" -}}
{{- else if eq $u "" -}}
{{- printf ":%s@" (urlquery $p | replace "+" "%20") -}}
{{- else -}}
{{- printf "%s:%s@" (urlquery $u | replace "+" "%20") (urlquery $p | replace "+" "%20") -}}
{{- end -}}
{{- end }}

{{- define "groundx.ranker.cache.settings" -}}
{{- dict
    "addr"   (include "groundx.ranker.cache.addr" .)
    "port"   (include "groundx.ranker.cache.port" .)
    "scheme" (include "groundx.ranker.cache.scheme" .)
    "type"   (include "groundx.ranker.cache.type" .)
  | toYaml -}}
{{- end }}
