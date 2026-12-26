{{- define "snowflake-proxy.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "snowflake-proxy.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{- define "snowflake-proxy.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "snowflake-proxy.labels" -}}
helm.sh/chart: {{ include "snowflake-proxy.chart" . }}
{{ include "snowflake-proxy.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "snowflake-proxy.selectorLabels" -}}
app.kubernetes.io/name: {{ include "snowflake-proxy.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "snowflake-proxy.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "snowflake-proxy.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{- define "snowflake-proxy.image" -}}
{{- printf "%s:%s" .Values.image.repository (.Values.image.tag | default .Chart.AppVersion) }}
{{- end }}

{{/* Fail the render on values that would break the proxy */}}
{{- define "snowflake-proxy.validate" -}}
{{- $p := .Values.proxy }}
{{- /* From a values file it is a float64, from --set an int64: compare the text */}}
{{- if not (regexMatch "^[0-9]+$" (toString $p.capacity)) }}
{{- fail "proxy.capacity must be a whole number, 0 for no limit" }}
{{- end }}
{{- with $p.ephemeralPortsRange }}
{{- if not (regexMatch "^[0-9]+:[0-9]+$" .) }}
{{- fail "proxy.ephemeralPortsRange must be \"<min>:<max>\"" }}
{{- end }}
{{- $range := splitList ":" . }}
{{- $min := index $range 0 | int }}
{{- $max := index $range 1 | int }}
{{- if or (lt $min 1025) (gt $max 65535) (ge $min $max) }}
{{- fail "proxy.ephemeralPortsRange must go up from 1025 or more to 65535 or less" }}
{{- end }}
{{- /* Both ends count: 50000:50019 is 20 ports */}}
{{- if and (gt (int $p.capacity) 0) (lt (add (sub $max $min) 1) (mul 2 (int $p.capacity))) }}
{{- fail "proxy.ephemeralPortsRange must be at least twice as wide as proxy.capacity" }}
{{- end }}
{{- end }}
{{- if .Values.service.enabled }}
{{- if not $p.ephemeralPortsRange }}
{{- fail "service.enabled needs proxy.ephemeralPortsRange: the Service publishes that range" }}
{{- end }}
{{- if ne (int .Values.replicaCount) 1 }}
{{- fail "service.enabled needs replicaCount: 1: every replica would take the same ports, and a forward reaches one" }}
{{- end }}
{{- $range := splitList ":" $p.ephemeralPortsRange }}
{{- if gt (sub (index $range 1 | int) (index $range 0 | int)) 99 }}
{{- fail "proxy.ephemeralPortsRange may span 100 ports at most with service.enabled: each port is an entry of the Service" }}
{{- end }}
{{- end }}
{{- range list $p.summaryInterval $p.natRetestInterval }}
{{- if not (regexMatch "^([0-9]+(\\.[0-9]+)?(ms|s|m|h))+$" (toString .)) }}
{{- fail (printf "%q is not a duration such as 30s, 1h or 1h30m" (toString .)) }}
{{- end }}
{{- end }}
{{- if .Values.metrics.enabled }}
{{- if or (lt (int .Values.metrics.port) 1025) (gt (int .Values.metrics.port) 65535) }}
{{- fail "metrics.port must be between 1025 and 65535: the proxy runs without capabilities" }}
{{- end }}
{{- end }}
{{- end }}
