terraform {
  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }
  backend "kubernetes" {
    secret_suffix = "state"
    namespace     = "terraform"
    config_path   = "~/.kube/config"
  }
}

provider "helm" {
  kubernetes = {
    config_path = "~/.kube/config"
  }
}

resource "terraform_data" "woodpecker_ci_forgejo_secret" {
  provisioner "local-exec" {
    command = "kubectl apply -f ${path.root}/../kubernetes/manifests/woodpecker-forgejo-sealed-secret.yaml"
  }
}

resource "terraform_data" "woodpecker_ci_grpc_secret" {
  provisioner "local-exec" {
    command = "kubectl apply -f ${path.root}/../kubernetes/manifests/woodpecker-grpc-sealed-secret.yaml"
  }
}

resource "helm_release" "woodpecker_ci" {
  depends_on = [
    terraform_data.woodpecker_ci_forgejo_secret,
    terraform_data.woodpecker_ci_grpc_secret,
  ]
  name       = "woodpecker"
  repository = "oci://ghcr.io/woodpecker-ci/helm"
  chart      = "woodpecker"
  version    = "3.7.8"

  namespace        = "woodpecker"
  create_namespace = true

  atomic          = true
  cleanup_on_fail = true

  values = [file("${path.root}/values/woodpecker.yaml")]
}

resource "helm_release" "sealed_secrets" {
  name       = "sealed-secrets"
  chart      = "sealed-secrets"
  repository = "https://bitnami.github.io/sealed-secrets"

  namespace = "kube-system"

  atomic          = true
  cleanup_on_fail = true

  values = [yamlencode({
    fullnameOverride = "sealed-secrets-controller"
  })]
}
