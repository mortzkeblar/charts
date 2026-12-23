{{/*
Modified from stone/helm-charts silverbullet 1.0.2 (MIT): image tag with the
-slim variant, git helpers and value checks added; the auth secret removed.
*/}}

{{- define "silverbullet.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "silverbullet.fullname" -}}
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

{{- define "silverbullet.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "silverbullet.labels" -}}
helm.sh/chart: {{ include "silverbullet.chart" . }}
{{ include "silverbullet.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "silverbullet.selectorLabels" -}}
app.kubernetes.io/name: {{ include "silverbullet.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "silverbullet.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "silverbullet.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/* The slim variant by default: no Chromium, so no Runtime API */}}
{{- define "silverbullet.image" -}}
{{- $tag := .Values.image.tag | default (printf "%s-slim" .Chart.AppVersion) -}}
{{- printf "%s:%s" .Values.image.repository $tag }}
{{- end }}

{{- define "silverbullet.claimName" -}}
{{- .Values.persistence.existingClaim | default (printf "%s-data" (include "silverbullet.fullname" .)) }}
{{- end }}

{{/* Whether the git configuration is mounted */}}
{{- define "silverbullet.gitCredentials" -}}
{{- if .Values.git.credentials.existingSecret }}true{{ end }}
{{- end }}

{{/*
Fails the render on values that would deploy something unsafe or broken.
*/}}
{{- define "silverbullet.validate" -}}
{{- with .Values.git.credentials }}
{{- if and .existingSecret (not (regexMatch "^https://[^/@]+" .url)) }}
{{- fail "git.credentials.url must be the https:// prefix of the Git host that gets the credentials" }}
{{- end }}
{{- end }}
{{- with .Values.git.restore }}
{{- if .enabled }}
{{- if not .url }}
{{- fail "git.restore.url is required when git.restore.enabled" }}
{{- end }}
{{- if or (not .path) (hasPrefix "/" .path) (regexMatch "(^|/)\\.\\.(/|$)" .path) }}
{{- fail "git.restore.path must be a folder relative to the data folder, without .." }}
{{- end }}
{{- end }}
{{- end }}
{{- if and .Values.gateway.enabled (not .Values.gateway.parentRefs) }}
{{- fail "gateway.parentRefs is required when gateway.enabled" }}
{{- end }}
{{- end }}

{{/* Environment shared by the server and the restore: data folder, HOME and git */}}
{{- define "silverbullet.gitEnv" -}}
- name: SB_FOLDER
  value: /data
# The root filesystem is read-only: git and the server write their dotfiles here
- name: HOME
  value: /tmp
{{- if or (include "silverbullet.gitCredentials" .) .Values.git.restore.enabled }}
- name: GIT_CONFIG_GLOBAL
  value: /etc/silverbullet/git/gitconfig
{{- end }}
# A missing credential fails at once instead of waiting for a password nobody types
- name: GIT_TERMINAL_PROMPT
  value: "0"
{{- end }}

{{- define "silverbullet.volumeMounts" -}}
- name: data
  mountPath: /data
- name: tmp
  mountPath: /tmp
{{- if or (include "silverbullet.gitCredentials" .) .Values.git.restore.enabled }}
- name: git
  mountPath: /etc/silverbullet/git
  readOnly: true
{{- end }}
{{- end }}
