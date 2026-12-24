{{- define "tor-relay.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "tor-relay.fullname" -}}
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

{{- define "tor-relay.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "tor-relay.labels" -}}
helm.sh/chart: {{ include "tor-relay.chart" . }}
{{ include "tor-relay.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "tor-relay.selectorLabels" -}}
app.kubernetes.io/name: {{ include "tor-relay.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "tor-relay.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "tor-relay.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{- define "tor-relay.image" -}}
{{- printf "%s:%s" .Values.image.repository (required "image.tag is required: the image has no tag per version" .Values.image.tag) }}
{{- end }}

{{- define "tor-relay.claimName" -}}
{{- .Values.persistence.existingClaim | default (printf "%s-data" (include "tor-relay.fullname" .)) }}
{{- end }}

{{- define "tor-relay.bridge" -}}
{{- if eq .Values.relay.mode "bridge" }}true{{ end }}
{{- end }}

{{/* The container security context, with the capability lyrebird needs to start */}}
{{- define "tor-relay.securityContext" -}}
{{- $ctx := deepCopy .Values.securityContext }}
{{- if include "tor-relay.bridge" . }}
{{- $caps := $ctx.capabilities | default dict }}
{{- $add := $caps.add | default list }}
{{- if not (has "NET_BIND_SERVICE" $add) }}
{{- $_ := set $caps "add" (append $add "NET_BIND_SERVICE") }}
{{- end }}
{{- $_ := set $ctx "capabilities" $caps }}
{{- end }}
{{- toYaml $ctx }}
{{- end }}

{{/*
Fails the render on values that would deploy something unsafe or broken.
*/}}
{{- define "tor-relay.validate" -}}
{{- $r := .Values.relay }}
{{- if not (has $r.mode (list "middle" "bridge" "exit")) }}
{{- fail "relay.mode must be middle, bridge or exit" }}
{{- end }}
{{- if not (regexMatch "^[A-Za-z0-9]{1,19}$" ($r.nickname | toString)) }}
{{- fail "relay.nickname is required: 1 to 19 letters and digits" }}
{{- end }}
{{- if not $r.contactInfo }}
{{- fail "relay.contactInfo is required: the Tor Project must be able to reach the operator" }}
{{- end }}
{{- if regexMatch "[\r\n]" (cat $r.contactInfo $r.address $r.bridge.distribution $r.bandwidth.rate $r.bandwidth.burst $r.accounting.max $r.accounting.start) }}
{{- fail "relay values other than relay.extraConfig must be one line each" }}
{{- end }}
{{- /* As int: values files give float64 and --set gives int64, which uniq tells apart */}}
{{- $ports := list (int $r.orPort) }}
{{- if include "tor-relay.bridge" . }}{{ $ports = append $ports (int $r.bridge.obfs4Port) }}{{ end }}
{{- if $r.metrics.enabled }}{{ $ports = append $ports (int $r.metrics.port) }}{{ end }}
{{- range $ports }}
{{- if or (lt . 1025) (gt . 65535) }}
{{- fail "relay ports must be between 1025 and 65535: the container binds them without privileges" }}
{{- end }}
{{- end }}
{{- if ne (len $ports) (len (uniq $ports)) }}
{{- fail "relay.orPort, relay.bridge.obfs4Port and relay.metrics.port must differ" }}
{{- end }}
{{- if not (has (toString $r.orPortFamily) (list "" "ipv4" "ipv6")) }}
{{- fail "relay.orPortFamily must be empty, ipv4 or ipv6" }}
{{- end }}
{{- if and (eq $r.mode "exit") (not $r.exit.policy) }}
{{- fail "relay.exit.policy is required in mode exit" }}
{{- end }}
{{- if and (ne $r.mode "exit") $r.exit.policy }}
{{- fail "relay.exit.policy is only read in mode exit" }}
{{- end }}
{{- if and $r.metrics.enabled (not $r.metrics.allowedNetworks) }}
{{- fail "relay.metrics.allowedNetworks is required when relay.metrics.enabled" }}
{{- end }}
{{- range $r.family }}
{{- if not (regexMatch "^\\$?[A-Fa-f0-9]{40}$" (toString .)) }}
{{- fail "relay.family takes fingerprints: 40 hexadecimal digits" }}
{{- end }}
{{- end }}
{{- end }}
