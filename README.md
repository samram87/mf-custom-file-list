# mf-custom-file-list

**Author:** Samuel Ramirez <sam@sramirez.net>  
**MiaForce LLC**

**mf-custom-file-list** is a customizable Files related list for Salesforce Lightning Experience.

It addresses the platform gap where standard Files related lists offer limited column configuration, filtering, and layout control on record pages.

Inspired by the [Salesforce IdeaExchange request](https://ideas.salesforce.com/s/idea/a0B8W00000GdkI0UAJ/customize-related-list-files) to customize the Files related list.

---

## Features

- **Custom Metadata configuration** (`MF_File_List_Config__mdt`) per object and record type
- **Automatic config resolution** on each record page based on object + record type
- **Configurable columns** via JSON (`Columns_JSON__c`)
- **Sort field and direction**, page size, file type filter
- **Upload toggle** and optional delete row action
- **LWC** `mfCustomFileList` for Lightning Record Pages

---

## Configuration model

Each `MF_File_List_Config__mdt` record defines how the Files list behaves for a target object.

| Field | Purpose |
|-------|---------|
| `Object_API_Name__c` | SObject API name (required) |
| `Record_Type_Developer_Name__c` | Record type developer name; blank = default for the object |
| `Section_Title__c` | Card title on the record page |
| `Columns_JSON__c` | `lightning-datatable` column definitions (JSON array) |
| `Sort_Field__c` | `title`, `fileType`, `contentSize`, `createdDate`, `createdDateLabel`, `ownerName` |
| `Sort_Direction__c` | `Asc` or `Desc` |
| `Page_Size__c` | Max files to load (1–200) |
| `File_Type_Filter__c` | Comma-separated extensions (e.g. `pdf,docx`) |
| `Allow_Upload__c` | Show `lightning-file-upload` |
| `Allow_Delete__c` | Show delete row action (UI only for now) |
| `Allow_Preview__c` | Reserve 1/3 width for inline image/PDF preview via Salesforce rendition URLs |
| `Is_Active__c` | Enable/disable the config |

### Resolution priority

1. Active config matching **object + record type developer name**
2. Active config matching **object** with blank record type (fallback)
3. No config → component shows setup message

### Example: record-type-specific config

Create two records for `Account`:

- `Account_Default` — `Object_API_Name__c = Account`, blank record type
- `Account_Partner` — `Object_API_Name__c = Account`, `Record_Type_Developer_Name__c = Partner`

Records with the Partner record type use the Partner config; all other Account records use the default.

---

## Deploy

```bash
sf org login web --alias myorg
sf project deploy start --manifest manifest/package.xml
sf org assign permset --name MF_Custom_File_List_User
```

---

## Usage

1. Deploy metadata and assign the permission set.
2. Open **Lightning App Builder** on a supported record page (e.g. Account, Opportunity).
3. Add **MF Custom File List** to the page and activate.
4. Add or adjust `MF_File_List_Config__mdt` records for your objects and record types.

Included demo configs: `Account_Default`, `Opportunity_Default`.

---

## Tests

```bash
sf apex run test --class-names MF_CustomFileListControllerTest --synchronous
```

---

## License

MIT — see [LICENSE](LICENSE).

> **Samuel Ramirez** <sam@sramirez.net> · **MiaForce LLC**  
> Salesforce Application Architect (14× certified, Triple Star Ranger). I design and deliver enterprise Salesforce solutions: LWC, Apex, Flow, integrations, and technical architecture.
>
> **Need help with a project?** [sramirez.net](https://sramirez.net) · [LinkedIn](https://www.linkedin.com/in/samrxm/) · [Trailhead](https://www.salesforce.com/trailblazer/sxmramirez) · [sam@sramirez.net](mailto:sam@sramirez.net)