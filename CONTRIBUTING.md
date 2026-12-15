# Contributing

Thanks for helping improve cvg-cyberrange.

## Before you open a pull request

Read [docs/HOW-IT-WORKS.md](docs/HOW-IT-WORKS.md) first: it shows which file controls what and where to make common changes.

1. Open an issue first for anything larger than a small fix, so we can agree on the approach.
2. Keep every lab target inside `10.10.10.0/24`. Changes must not add a route from the lab to a home or corporate network.
3. Never commit secrets, `.env`, `.vault-pass`, the vault file, Terraform state or ISOs. Use the `*.example` files.
4. Run the offline checks and make sure they pass:

   ```bash
   make validate lint
   ```

   This runs `packer validate`, `terraform validate`, `ansible-playbook --syntax-check`, `yamllint`, `ansible-lint`, `shellcheck`, `packer fmt`, `terraform fmt` and, when Vagrant is installed, `vagrant validate`.
   CI runs the same checks on every pull request, so a red check means one of them failed.
5. Update the README or `docs/` when you change behavior, a variable or a step.

## Pull requests

- One topic per pull request, with a short description of what changed and why.
- Say which path you tested (Path A Proxmox, Path B laptop, or offline checks only) and which profile (`full` or `lite`).
- Use American English in docs and comments.

## License

By contributing, you agree that your contributions are licensed under the [MIT License](LICENSE).
