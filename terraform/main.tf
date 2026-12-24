terraform {
  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.0"
    }
  }
  backend "kubernetes" {
    secret_suffix = "state"
    namespace     = "terraform"
    config_path   = "~/.kube/config"
  }
}

variable "kubernetes_config" {
  default = "~/.kube/config"
}

provider "helm" {
  kubernetes = {
    config_path = var.kubernetes_config
  }
}

provider "kubernetes" {
  config_path = var.kubernetes_config
}

resource "kubernetes_manifest" "forgejo_namespace" {
  manifest = yamldecode(file("${path.root}/../kubernetes/manifests/forgejo-namespace.yaml"))
}

resource "kubernetes_manifest" "forgejo_runner_codeberg_secret" {
  depends_on = [kubernetes_manifest.forgejo_namespace]
  manifest   = yamldecode(file("${path.root}/../kubernetes/manifests/forgejo-codeberg-sealed-secret.yaml"))
}

resource "helm_release" "forgejo_runner_codeberg" {
  depends_on = [
    kubernetes_manifest.forgejo_runner_codeberg_secret,
  ]
  name       = "forgejo-runner-codeberg"
  chart      = "forgejo-runner"
  repository = "oci://codeberg.org/wrenix/helm-charts"

  namespace        = "forgejo"
  create_namespace = true

  atomic          = true
  cleanup_on_fail = true

  values = [file("${path.root}/values/forgejo-runner-codeberg.yaml")]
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

resource "helm_release" "cert_manager" {
  name       = "cert-manager"
  chart      = "cert-manager"
  repository = "oci://quay.io/jetstack/charts"

  version          = "v1.21.3"
  namespace        = "cert-manager"
  create_namespace = true

  atomic          = true
  cleanup_on_fail = true

  values = [yamlencode({
    crds = {
      enabled = true
    }
  })]
}

resource "helm_release" "prometheus" {
  name       = "prometheus"
  chart      = "prometheus"
  repository = "oci://ghcr.io/prometheus-community/charts"
  version    = "31.3.1"

  namespace        = "monitoring"
  create_namespace = true

  atomic          = true
  cleanup_on_fail = true

  values = [file("${path.root}/values/prometheus.yaml")]
}

resource "helm_release" "grafana" {
  name       = "grafana"
  chart      = "grafana"
  repository = "oci://ghcr.io/grafana-community/helm-charts"
  version    = "15.3.0"

  namespace        = "monitoring"
  create_namespace = true

  atomic          = true
  cleanup_on_fail = true

  values = [file("${path.root}/values/grafana.yaml")]
}

resource "kubernetes_manifest" "selfsigned_issuer" {
  depends_on = [helm_release.cert_manager]
  manifest   = yamldecode(file("${path.root}/../kubernetes/manifests/cert-manager/selfsigned-issuer.yaml"))
}

resource "kubernetes_manifest" "root_certificate" {
  depends_on = [kubernetes_manifest.selfsigned_issuer]
  manifest   = yamldecode(file("${path.root}/../kubernetes/manifests/cert-manager/root-certificate.yaml"))
}

resource "kubernetes_manifest" "root_issuer" {
  depends_on = [kubernetes_manifest.root_certificate]
  manifest   = yamldecode(file("${path.root}/../kubernetes/manifests/cert-manager/root-issuer.yaml"))
}

resource "kubernetes_manifest" "traefik_https_redirect" {
  manifest = yamldecode(file("${path.root}/../kubernetes/manifests/traefik-https-redirect-middleware.yaml"))
}

resource "kubernetes_manifest" "searxng_namespace" {
  manifest = yamldecode(file("${path.root}/../kubernetes/manifests/searxng-namespace.yaml"))
}

resource "kubernetes_manifest" "searxng_sealed_secret" {
  depends_on = [kubernetes_manifest.searxng_namespace]
  manifest   = yamldecode(file("${path.root}/../kubernetes/manifests/searxng-sealed-secret.yaml"))
}

resource "helm_release" "searxng" {
  depends_on = [kubernetes_manifest.searxng_sealed_secret]
  name       = "searxng"
  chart      = "searxng"
  repository = "../kubernetes/charts"

  namespace = "searxng"

  atomic          = true
  cleanup_on_fail = true

  values = [file("${path.root}/values/searxng.yaml")]
}
