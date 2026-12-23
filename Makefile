SHELL := /usr/bin/env bash
KIND_CLUSTER ?= kind
KUBE_CONTEXT ?= kind-$(KIND_CLUSTER)
NAMESPACE ?= infraflow

.PHONY: secret deploy status app argocd lint template local-up local-down logs

secret: ## Create/update the K8s secret from .env
	@bash ./scripts/create-k8s-secret.sh $(KUBE_CONTEXT) $(NAMESPACE) .env

deploy: ## Hand the Helm chart to Argo CD
	@kubectl --context $(KUBE_CONTEXT) apply -f argocd/application.yml

status: ## Nodes, pods, Argo CD apps
	@kubectl --context $(KUBE_CONTEXT) get nodes
	@kubectl --context $(KUBE_CONTEXT) get pods -n $(NAMESPACE)
	@kubectl --context $(KUBE_CONTEXT) get applications -n argocd

app: ## Website on http://localhost:8081
	@kubectl --context $(KUBE_CONTEXT) port-forward -n $(NAMESPACE) service/infraflow-nginx 8081:80

argocd: ## Argo CD on https://localhost:8082
	@kubectl --context $(KUBE_CONTEXT) port-forward -n argocd service/argocd-server 8082:443

logs:
	@kubectl --context $(KUBE_CONTEXT) logs -n $(NAMESPACE) deployment/infraflow-django -f

lint:
	@helm lint helm/infraflow-stack

template:
	@helm template infraflow helm/infraflow-stack --namespace $(NAMESPACE)

local-up:
	@docker compose up -d --build

local-down:
	@docker compose down
