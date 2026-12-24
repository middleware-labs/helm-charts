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
{{/*
Bytes in a Kubernetes memory quantity such as 512Mi, 1Gi or 1000M.
*/}}
{{- define "mw-kube-agent.memoryBytes" -}}
{{- $quantity := toString . -}}
{{- $bytes := 0.0 -}}
{{- $matched := false -}}
{{- range list (list "Ki" 1024.0) (list "Mi" 1048576.0) (list "Gi" 1073741824.0) (list "Ti" 1099511627776.0) (list "k" 1000.0) (list "M" 1000000.0) (list "G" 1000000000.0) (list "T" 1000000000000.0) -}}
{{- if and (not $matched) (hasSuffix (index . 0) $quantity) -}}
{{- $bytes = mulf (float64 (trimSuffix (index . 0) $quantity)) (index . 1) -}}
{{- $matched = true -}}
{{- end -}}
{{- end -}}
{{- if not $matched -}}
{{- $bytes = float64 $quantity -}}
{{- end -}}
{{- $bytes -}}
{{- end }}

{{/*
GOMEMLIMIT env entry for an agent container: goMemLimit.percentage of the container's memory
limit, in MiB. The Go GC then works harder before the container reaches its limit instead of
being OOM-killed; it matches memory_limiter's limit_percentage in the agent configs. Renders
nothing when goMemLimit is disabled or the container has no memory limit.
Usage: include "mw-kube-agent.goMemLimitEnv" (dict "root" $ "resources" .Values.deployment.resources)
*/}}
{{- define "mw-kube-agent.goMemLimitEnv" -}}
{{- $memory := ((.resources).limits).memory -}}
{{- if and .root.Values.goMemLimit.enabled $memory -}}
{{- $bytes := include "mw-kube-agent.memoryBytes" $memory | float64 -}}
{{- $limitMiB := divf (mulf $bytes (float64 .root.Values.goMemLimit.percentage)) (mulf 100.0 1048576.0) | floor | int64 -}}
- name: GOMEMLIMIT
  value: {{ printf "%dMiB" $limitMiB | quote }}
{{- end -}}
{{- end }}

{{/*
Resources of the agent container in the daemonset: daemonset.resources, with a memory limit below
continuousProfiling.minMemoryLimit raised to it when continuous profiling is on.
*/}}
{{- define "mw-kube-agent.daemonsetResources" -}}
{{- $resources := deepCopy (.Values.daemonset.resources | default dict) -}}
{{- $limit := ($resources.limits).memory -}}
{{- $minimum := (.Values.continuousProfiling).minMemoryLimit -}}
{{- if and (.Values.continuousProfiling).enabled $limit $minimum -}}
{{- if lt (include "mw-kube-agent.memoryBytes" $limit | float64) (include "mw-kube-agent.memoryBytes" $minimum | float64) -}}
{{- $_ := set $resources.limits "memory" $minimum -}}
{{- end -}}
{{- end -}}
{{- toYaml $resources -}}
{{- end }}

{{/*
internalTrafficPolicy of mw-service: service.internalTrafficPolicy when set, otherwise Local,
or Cluster on EKS Fargate where Fargate nodes have no agent pod.
*/}}
{{- define "mw-kube-agent.serviceInternalTrafficPolicy" -}}
{{- $policy := .Values.service.internalTrafficPolicy | default (ternary "Cluster" "Local" .Values.providers.eks.fargate.enabled) -}}
{{- if not (has $policy (list "Local" "Cluster")) -}}
{{- fail (printf "service.internalTrafficPolicy must be Local or Cluster, got %q" $policy) -}}
{{- end -}}
{{- $policy -}}
{{- end }}

{{/*
trafficDistribution of mw-service: service.trafficDistribution, only on Kubernetes 1.34 and
later, where all three values are available by default. Empty when unset.
*/}}
{{- define "mw-kube-agent.serviceTrafficDistribution" -}}
{{- with .Values.service.trafficDistribution -}}
{{- if not (has . (list "PreferSameNode" "PreferSameZone" "PreferClose")) -}}
{{- fail (printf "service.trafficDistribution must be PreferSameNode, PreferSameZone or PreferClose, got %q" .) -}}
{{- end -}}
{{- if semverCompare ">=1.34-0" $.Capabilities.KubeVersion.Version -}}
{{- . -}}
{{- end -}}
{{- end -}}
{{- end }}
