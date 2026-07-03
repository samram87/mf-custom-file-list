# mf-custom-file-list

**mf-custom-file-list** is a customizable Files related list for Salesforce Lightning Experience, built by **Samuel Ramirez at MiaForce LLC**.

It addresses the platform gap where standard Files related lists offer limited column configuration, filtering, and layout control on record pages.

Inspired by the [Salesforce IdeaExchange request](https://ideas.salesforce.com/s/idea/a0B8W00000GdkI0UAJ/customize-related-list-files) to customize the Files related list.

---

## Status

Project initialized — implementation in progress.

---

## Prerequisites

- Salesforce CLI (`sf`)
- A Salesforce org (Developer, Sandbox, or Scratch Org)

---

## Project structure

```
mf-custom-file-list/
├── config/
│   └── project-scratch-def.json
├── force-app/
│   └── main/
│       └── default/
├── manifest/
│   └── package.xml
└── sfdx-project.json
```

---

## Getting started

```bash
# Authorize an org
sf org login web --alias myorg

# Deploy when metadata is available
sf project deploy start --manifest manifest/package.xml
```

---

## License

MIT — see [LICENSE](LICENSE).
