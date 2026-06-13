# CRM property shapes

This reference defines the JSON shape `setup-crm.sh` expects when `crm.properties_path` is non-null in the v1 trace. The properties file at that path is parsed by `setup-crm.sh` and posted to HubSpot or Pipedrive per the active CRM tool.

## File format

The properties file is JSON. Markdown was considered and rejected: parsing markdown tables inside bash is fragile, and the file is machine-emitted from the spec phase anyway. If a spec author writes properties in markdown, convert to JSON before deploy.

Shape:

```json
{
  "object": "contacts" | "deals",
  "properties": [
    {
      "name": "internal_field_name",
      "label": "Human-readable label",
      "type": "string" | "enum" | "number" | "date" | "datetime" | "bool",
      "options": ["only", "if", "type", "is", "enum"],
      "description": "Optional one-line description"
    }
  ]
}
```

One file per object. If a spec needs both contact and deal properties, the spec emits two files and the trace references both via `crm.properties_path` (an array, not a string, in that case; v1 ships single-file only).

## HubSpot mapping

`POST https://api.hubapi.com/crm/v3/properties/${object}` with body:

```json
{
  "name": "<internal_field_name>",
  "label": "<label>",
  "type": "string",
  "fieldType": "text",
  "groupName": "contactinformation",
  "description": "<description>"
}
```

Type mapping (left = our shape, right = HubSpot):
- `string` -> `type: "string"`, `fieldType: "text"`
- `enum` -> `type: "enumeration"`, `fieldType: "select"`, plus `options: [{label, value}, ...]`
- `number` -> `type: "number"`, `fieldType: "number"`
- `date` -> `type: "date"`, `fieldType: "date"`
- `datetime` -> `type: "datetime"`, `fieldType: "date"`
- `bool` -> `type: "bool"`, `fieldType: "booleancheckbox"`

`groupName` defaults to `contactinformation` for contacts, `dealinformation` for deals. The spec can override per property by including a `group` field.

## Pipedrive mapping

`POST ${PIPEDRIVE_BASE}/api/v2/personFields` (for contacts) or `/api/v2/dealFields` (for deals) with body:

```json
{
  "name": "<label>",
  "field_type": "varchar"
}
```

Type mapping (left = our shape, right = Pipedrive `field_type`):
- `string` -> `varchar`
- `enum` -> `enum` with `options: [{label}, ...]` array
- `number` -> `double`
- `date` -> `date`
- `datetime` -> `date` (Pipedrive does not distinguish; lossy)
- `bool` -> `enum` with two options `["yes","no"]` (Pipedrive has no native bool)

Pipedrive `name` is what appears in the UI; the internal `key` is auto-generated. To reference the property later in deal logic, fetch it back via GET and capture the `key` field.

## Idempotency

Before POST, `setup-crm.sh` GETs the existing properties list and skips any property whose `name` (Pipedrive) or `name` (HubSpot internal) already matches. This is safe: re-running the script after partial failure picks up where it left off without duplicating properties.

## Failure modes

- 400 from HubSpot: usually a duplicate property name OR a `groupName` that does not exist. Surface the response body to the user and continue with the next property.
- 403 from HubSpot: insufficient scope. The token is missing `crm.schemas.contacts.write` or `crm.schemas.deals.write`. Exit non-zero with "rotate token with required scope."
- 400 from Pipedrive: usually a duplicate `name` or an unsupported `field_type`. Same surface-and-continue posture.
- 401 from either: token rotated or revoked. Exit non-zero immediately, do not continue to the next property.
