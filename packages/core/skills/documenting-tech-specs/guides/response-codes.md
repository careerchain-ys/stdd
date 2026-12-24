# Response code system

A convention that gives every response an API returns a code with a fixed meaning. The code is the key for matching API design, screen design,
test design and logs. `API_DESIGN.md` holds the condition under which a code occurs, `SCREEN_DESIGN.md` holds the screen behavior when it is received,
and the test designs hold the coverage of both.

Of the defaults in this guide, **the meaning of the bands and the granularity of numbering are fixed as STDD defaults**. How feature prefixes are written and the list of common codes
can be overridden with `response_codes` in `.stdd.config.yml` (§5).

## 1. Shape of a response

Every response (including success) carries a code.

| Field | Required | Content |
| --- | --- | --- |
| `code` | ✅ | Response code. Design documents, tests and logs are matched by this value |
| `commonCode` | – | Category name of a common code (§4). Present only on codes in the common code range |
| `data` | – | Payload on success |
| `message` | – | Supplementary information for developers. Not text to show to end users |
| `details` | – | Structured data for the screen to insert into its text (paths of the violating items, etc.). Write its structure in the response specification of `API_DESIGN.md` |

- The screen chooses the text shown to end users from `code` (the source of truth for the text is the text and state catalog in `SCREEN_DESIGN.md`). Do not show `message` on the screen.
- By looking at `commonCode`, the screen can fall back to the common default behavior even when it receives a code it does not know.
- The source of truth for the shape of responses (schema, HTTP status, set of allowed codes) is `API_SPEC.md` in common (or a definition file such as OpenAPI).

## 2. Format

`<feature prefix>-<1-digit band><3-digit serial number>`. Examples: `ORD-0001` / `ORD-1001` / `ORD-9001`.

| Kind | Serial number | Where it is defined |
| --- | --- | --- |
| Feature-specific codes | `001`–`799` | `API_DESIGN.md` of that feature |
| Common code range | `800`–`999` | Assigned in §4. Each feature's `API_DESIGN.md` also has rows for them |

- The numeric part is fixed at 4 digits. If the number of digits varied, a short code could match the beginning of a long one (`ORD-180` and `ORD-1800`) and be mistaken for it in a search.
- Common codes are also numbered per feature (`ORD-1800`, `USR-1800`), so that the code alone tells which API responded. `commonCode` holds the category.
- The feature prefix corresponds to `<feature>` in the requirement ID and is unique within the project. The default is 3 to 4 uppercase letters (can be changed in §5).
- In the implementation, write the code as a literal string constant. Building it like `"ORD-" + n` makes it impossible to find the implementation by searching.

## 3. Bands and granularity of numbering

### 3.1 Bands (the first digit)

| Band | Category | Nature as seen from the screen |
| --- | --- | --- |
| `0` | Success | The request was fulfilled. The screen performs its success behavior (transition, reflecting the result) |
| `1` | Recoverable rejection | A rejection anticipated by the business that **the end user can recover from by correcting input or selections**. The screen shows the reason inside the form |
| `9` | Error | Not recoverable by the end user's operation (permission, inconsistent state, failure). The screen shows a generic error or a way to leave |

Errors use `9` rather than `2` so that they are not misread as the HTTP status (such as `200`) in the same table.

### 3.2 One code per branch

**Assign one code to each branch where processing ends by returning a response.** Count the places in the procedure of `API_DESIGN.md` and in the decision tables of the feature rules
where "a response is returned and processing ends", and create that many codes.

- Each rejection row of a decision table is a separate branch. Even if the screen presents them the same way, use different codes when the conditions differ.
- **Split success as well, by each kind of result the caller should distinguish.**

  | Operation | Results to split |
  | --- | --- |
  | List / search | Returned 1 or more / there were 0 |
  | Idempotent create | Newly created / returned the target already created with the same key |
  | Update | The value changed / the value was the same and did not change |
  | Idempotent delete | Deleted / did not exist in the first place |
  | Batch processing | All succeeded / some succeeded (the rest in `details`) |

  Splitting makes sure the test design has a row for "when there are 0". With a single code, you cannot detect the mistake of returning the ordinary success code when there are 0.
- When various inputs reach one branch, use 1 code and express the breakdown in `details` (input validation violations use 1 code, with the violating items in `details`).
- When in doubt, split. Combine only when you can say for certain that the caller does not distinguish them. Splitting later only takes adding a code, but
  if they stay combined, both the screen and the tests miss results that should be distinguished.
- A code is self-contained within the API. Do not change the code depending on which screen calls it.

### 3.3 Do not reuse a code once assigned

Deprecate codes that are no longer needed, and do not reuse the number for another meaning, because that would change the meaning of past logs and tests.

## 4. Common codes

Categories with the same meaning and the same default behavior across features. The default list is as follows.

| commonCode | Band + serial number | HTTP | Meaning | Default screen behavior |
| --- | --- | --- | --- | --- |
| `VALIDATION_ERROR` | `1800` | 422 | Violation of the request's format, type, required fields or length | Show an inline error on the items `details` points to. Keep the input |
| `AUTH_REQUIRED` | `9800` | 401 | Not authenticated / session expired | Go to the login screen. Keep the return destination |
| `NOT_FOUND` | `9820` | 404 | The target does not exist or cannot be read | If the target is the main subject of the screen, show a "not found" state and offer a way back to the list |
| `INTERNAL_ERROR` | `9900` | 500 | Internal server error | Show generic error text and a way to retry. Keep the input |

- A communication failure (no response) is not an API code, so the screen handles it as `NETWORK_ERROR` with the same default behavior as `INTERNAL_ERROR`.
- A target the caller has no permission to read gets the same response as a target that does not exist (`NOT_FOUND`). When the target is allowed to be visible and only the operation is refused, use a feature-specific code in the `9` band.
- In the screen design, common codes may be handled by a summary row per band. Use an individual row only when the behavior differs from the default, and write the reason.

## 5. Overriding in the settings

```yaml
response_codes:
  feature_code_pattern: "^[A-Z]{3,4}$"   # How feature prefixes are written (regular expression)
  common_codes:                          # List of common codes. If written, it replaces the table in §4
    - name: VALIDATION_ERROR
      code: "1800"
      http: 422
      meaning: "Violation of the request's format, type, required fields or length"
      default_behavior: "Show an inline error on the items details points to"
```

- `code` in `common_codes` is 4 digits, band + serial number, and the serial number is `800`–`999`. The band follows the meanings in §3.1.
- Items you do not write keep §4 and the default notation.

## 6. Division of responsibility with the requirements

- `REQUIREMENTS.md` describes errors as seen by the end user (what happens in which situation, and what they can do next) in the acceptance criteria. Do not write codes there.
- `API_DESIGN.md` describes which branch and which code realizes that acceptance criterion.
- `SCREEN_DESIGN.md` describes the screen behavior and text when the code is received.

The same convention can be used in the `single` lineup (`TECH_DESIGN.md`). In that case, write the behavior for each code in the error handling strategy table of TECH_DESIGN.
