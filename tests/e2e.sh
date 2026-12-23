#!/usr/bin/env bash
# The template on a real Argo Workflows in a kind cluster: the published image, against a stand-in for cPanel on this machine.
#   tests/e2e.sh <a checkout of arabyhost/cpanel-deploy, which has the stand-in>
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
template=$here/templates/cpanel-deploy/1.0.0
work=$(mktemp -d)

kind create cluster --wait 120s
kubectl create namespace argo
# the quick start brings an artifact repository, and the default service account may run workflows
kubectl apply --server-side -n argo -f https://github.com/argoproj/argo-workflows/releases/latest/download/quick-start-minimal.yaml > /dev/null
kubectl config set-context --current --namespace argo
kubectl get deployments,serviceaccounts
kubectl wait deployment --all --for=condition=Available --timeout=300s

host=$(docker network inspect kind -f '{{range .IPAM.Config}}{{println .Gateway}}{{end}}' | grep -m1 -F .)
mkdir -p "$work/home/public_html"
echo old > "$work/home/public_html/index.html"
echo photo > "$work/home/public_html/photo.jpg"
openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj "/CN=$host" -addext "subjectAltName=IP:$host" -keyout "$work/key.pem" -out "$work/cert.pem" 2> /dev/null
(cd "$1" && go build -o "$work/serve" ./internal/standin/serve)
"$work/serve" "$host:2083" "$work/cert.pem" "$work/key.pem" "$work/home" &
serve=$!
trap 'kill "$serve"' EXIT
# the published image, with the stand-in's certificate as the one it trusts
printf 'FROM ghcr.io/arabyhost/cpanel-deploy:1\nCOPY cert.pem /etc/ssl/certs/ca-certificates.crt\n' | docker build -q -t cpanel-deploy:test -f - "$work"
kind load docker-image cpanel-deploy:test

kubectl create secret generic cpanel --from-literal=token=TESTTOKEN
kubectl create secret generic wrong --from-literal=token=WRONG
kubectl apply -f "$template/manifests.yaml"

deploy() { # <name> <secret> <how it ends>
  # the sample itself, with a build that needs no internet
  python3 - "$template/samples/build-and-deploy.yaml" "$1" "$2" "$host" > "$work/$1.yaml" <<'PY'
import sys, yaml
file, name, secret, host = sys.argv[1:]
flow = yaml.safe_load(open(file))
flow["metadata"] = {"name": name}
website, build = flow["spec"]["templates"]
given = website["steps"][1][0]["arguments"]["parameters"]
given[:] = [dict(one, value=host) if one["name"] == "host" else one for one in given]
given += [{"name": "secret", "value": secret}, {"name": "image", "value": "docker.io/library/cpanel-deploy:test"}]
del build["inputs"]
build["container"].update(image="docker.io/library/alpine:3", args=["mkdir -p dist/assets && echo new > dist/index.html && echo app > dist/assets/app.js && echo map > dist/assets/app.js.map"])
yaml.safe_dump(flow, sys.stdout)
PY
  kubectl create -f "$work/$1.yaml"
  kubectl wait "workflow/$1" --for="jsonpath={.status.finishedAt}" --timeout=300s
  if test "$(kubectl get workflow "$1" -o "jsonpath={.status.phase}")" != "$3"; then
    kubectl get pods; kubectl get workflow "$1" -o yaml; kubectl logs -l "workflows.argoproj.io/workflow=$1" -c main --tail=30; exit 1
  fi
  # what the build and the deploy step wrote
  kubectl logs -l "workflows.argoproj.io/workflow=$1" -c main --tail=-1 | tee "$work/said"
}

deploy refused wrong Failed
# cPanel refused the token, nothing broke before that
grep -qi token "$work/said"
test "$(cat "$work/home/public_html/index.html")" = old

deploy website cpanel Succeeded
if grep -q TESTTOKEN "$work/said"; then echo 'the token is in the log' >&2; exit 1; fi
cd "$work/home/public_html"
test "$(cat index.html)" = new
test "$(cat assets/app.js)" = app
test "$(cat photo.jpg)" = photo
test ! -e assets/app.js.map
echo 'All good.'
