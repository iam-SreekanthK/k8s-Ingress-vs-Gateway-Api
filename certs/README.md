# Local TLS certificate generation

No certificate or private key is included in this repository. Follow Step 05 in [`../K8S-EXECUTION-ORDER.md`](../K8S-EXECUTION-ORDER.md) to install mkcert and generate `fintech-lab.crt` and `fintech-lab.key` on Windows or Linux. The generated files belong in this directory and are ignored by Git.

Never share the mkcert CA private key (`rootCA-key.pem`). These certificates are only for isolated local development, not production.
