# cPanel deploy for Argo Workflows

Deploys what a workflow built to any cPanel hosting account, with an API token. No SSH, no FTP, nothing to install on the server.

Shared hosting plans often come without SSH, so `rsync` has nothing to connect to. cPanel's API is there on every plan that has API tokens. The template packs the folder, uploads it in one request, unpacks it over `public_html` and removes the archive.

## Install the template

```bash
kubectl apply -f https://raw.githubusercontent.com/arabyhost/argo-cpanel-deploy/v1.0.0/templates/cpanel-deploy/1.0.0/manifests.yaml
```

Apply it in the namespace of your workflows. To share it with every namespace, change its kind to `ClusterWorkflowTemplate` and add `clusterScope: true` beside the name in `templateRef`.

## The token

In cPanel open **Security › Manage API Tokens**, choose **Create** and copy the token. cPanel shows it once. Keep it in a Secret, under the name `token`:

```bash
kubectl create secret generic cpanel --from-literal=token=YOUR_TOKEN
```

The token can do all that the account can. Make one for each project, so you can revoke it alone. If the menu is missing, your hosting company has switched API tokens off. [ArabyHost](https://arabyhost.com/en/) has them on in its website plans.

## Use it

Hand the folder over as an artifact:

```yaml
        - - name: deploy
            templateRef: {name: cpanel-deploy, template: deploy}
            arguments:
              artifacts:
                - {name: site, from: "{{steps.build.outputs.artifacts.site}}"}
              parameters:
                - {name: host, value: server.example.com}
                - {name: username, value: demo}
                - {name: exclude, value: "*.map"}
```

A whole workflow that clones, builds and deploys is in [samples](https://github.com/arabyhost/argo-cpanel-deploy/tree/main/templates/cpanel-deploy/1.0.0/samples). Passing an artifact between two steps needs an [artifact repository](https://argo-workflows.readthedocs.io/en/latest/configure-artifact-repository/). A site that needs no build needs none either: give the step a `git` artifact.

```yaml
              artifacts:
                - name: site
                  git: {repo: "https://github.com/you/website.git", depth: 1}
```

## Artifact

`site` is the folder with the built site.

## Parameters

| Name | What it is | Default |
|---|---|---|
| `host` | The server's own name, the one in the address of your cPanel. The port is 2083, or write `name:port`. Not a domain that sits behind Cloudflare or another proxy. | required |
| `username` | The cPanel username | required |
| `source` | The folder to deploy, inside the artifact | the whole artifact, without `.git` and `.env` |
| `target` | The folder that receives it, inside the account's home | `public_html` |
| `exclude` | Names or paths to leave out, separated by commas or lines | none |
| `secret` | The Secret that holds the API token, under the name `token` | `cpanel` |
| `image` | The image that does the work, for teams that keep their own copy | `ghcr.io/arabyhost/cpanel-deploy:1` |

## Good to know

- **Nothing is deleted.** Files that the server has and the build lacks stay there. Uploads and `.htaccess` survive, and so do old assets.
- **It is not atomic.** Files are replaced one after the other, so a visitor can meet a mix of old and new for a moment.
- **It runs no commands on the server.** For `composer install` or a migration you need SSH or cPanel's Git Version Control. The guide to [automatic deploys from GitHub to cPanel hosting](https://arabyhost.com/en/guides/deploy-from-github/) compares the ways.
- The token is in neither the log nor the command line.

The same tool runs as a [Tekton task](https://github.com/arabyhost/tekton-cpanel-deploy), a [GitHub action, a Woodpecker or Drone plugin and a GitLab CI job](https://github.com/arabyhost/cpanel-deploy), and as a [Buildkite plugin](https://github.com/arabyhost/cpanel-deploy-buildkite-plugin). To watch the account afterwards there is a [Prometheus exporter for cPanel](https://github.com/arabyhost/cpanel_exporter).

MIT license. Made by [ArabyHost](https://arabyhost.com/en/), web hosting and domains for Egypt and the Arab world. This is not a product of cPanel, L.L.C.
