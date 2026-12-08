{{/*
Expand the name of the chart.
*/}}
{{- define "mw-kube-agent.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "mw-kube-agent.fullname" -}}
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

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "mw-kube-agent.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "mw-kube-agent.labels" -}}
helm.sh/chart: {{ include "mw-kube-agent.chart" . }}
{{ include ".Values.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define ".Values.selectorLabels" -}}
app.kubernetes.io/name: {{ include "mw-kube-agent.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Selector labels for the Event Collector (HPA mode)
*/}}
{{- define "eventCollector.selectorLabels" -}}
app.kubernetes.io/name: {{ include "mw-kube-agent.name" . }}-event-collector
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Selector labels for OpsAI
*/}}
{{- define "opsai.selectorLabels" -}}
app.kubernetes.io/name: {{ include "mw-kube-agent.name" . }}-opsai
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Selector labels for Synthetic Monitoring
*/}}
{{- define "syntheticMonitoring.selectorLabels" -}}
app.kubernetes.io/name: {{ include "mw-kube-agent.name" . }}-synthetic-monitoring
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Selector labels for the CNM Kubernetes metadata cache
*/}}
{{- define "obiK8sCache.selectorLabels" -}}
app.kubernetes.io/name: {{ include "mw-kube-agent.name" . }}-obi-k8s-cache
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
host:port of the CNM Kubernetes metadata cache, empty when the cache is disabled
*/}}
{{- define "obiK8sCache.address" -}}
{{- if and .Values.cloudNetworkMonitoring.enabled .Values.cloudNetworkMonitoring.k8sCache.enabled -}}
{{ .Values.cloudNetworkMonitoring.k8sCache.name }}.{{ .Release.Namespace }}.svc:{{ .Values.cloudNetworkMonitoring.k8sCache.port }}
{{- end -}}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "mw-kube-agent.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "mw-kube-agent.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Create the priority class name
*/}}
{{- define "mw-kube-agent.priorityClassName" -}}
{{- if .Values.priorityClass.create }}
{{- default (include "mw-kube-agent.fullname" .) .Values.priorityClass.name }}
{{- else }}
{{- default "default" .Values.priorityClass.name }}
{{- end }}
{{- end }}

{{/*
Detect the Kubernetes provider
*/}}
{{- define "mw-kube-agent.provider" -}}
{{- if .Values.providers.openshift.enabled -}}
openshift
{{- else if .Values.providers.gke.autopilot -}}
gke-autopilot
{{- else if .Values.providers.eks.fargate.enabled -}}
eks-fargate
{{- else -}}
kubernetes
{{- end -}}
{{- end -}}