<!--
  Header for the complete example README. Edit this file, then run `just docs`
  (or ./Sort-LdoTerraform.ps1 -IncludeExamples) to regenerate the section between the markers.
  The example's main.tf is embedded into the README automatically (see .terraform-docs.yml).
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>

# Complete example

> **Warning:** applying this makes two real AWS accounts, which stay for about 90 days after they are
> closed. Read it, but do not apply it to try the module. See
> [Trying it](../../README.md#trying-it).

Two accounts, each in an organizational unit made in the same call, with tags. `libre-devops-prod` is
protected. `libre-devops-sandbox` is not, and closes when it is taken out of `accounts`. It needs the
management account of an organisation.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
