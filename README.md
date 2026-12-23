# cPanel deploy for Argo Workflows

[![Tests](https://github.com/arabyhost/argo-cpanel-deploy/actions/workflows/tests.yml/badge.svg)](https://github.com/arabyhost/argo-cpanel-deploy/actions/workflows/tests.yml)

A workflow template that deploys a built site to any cPanel hosting account with an API token. No SSH, no FTP, nothing to install on the server.

```bash
kubectl apply -f https://raw.githubusercontent.com/arabyhost/argo-cpanel-deploy/v1.0.0/templates/cpanel-deploy/1.0.0/manifests.yaml
```

- [How to set it up and every parameter](templates/cpanel-deploy/1.0.0/README.md)
- [A whole workflow that clones, builds and deploys](templates/cpanel-deploy/1.0.0/samples/build-and-deploy.yaml)
- [All the ways to deploy from GitHub to cPanel hosting](https://arabyhost.com/en/guides/deploy-from-github/), compared

## Developing

`tests/e2e.sh` needs `kind`, `kubectl` and Go. It starts a cluster, installs Argo Workflows and deploys with the published image to a stand-in for cPanel, which comes from a checkout of [arabyhost/cpanel-deploy](https://github.com/arabyhost/cpanel-deploy). It runs on every change.

## License

MIT, see [LICENSE](LICENSE). Made by [ArabyHost](https://arabyhost.com/en/), web hosting and domains for Egypt and the Arab world.
