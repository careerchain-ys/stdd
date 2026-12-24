# Figma UI capture guide - capturing screens with Playwright MCP and importing them into Figma

The procedure for operating and capturing the implemented UI with Playwright MCP during reverse engineering and organizing it as a Figma design file.

---

## Purpose

- Collect **visual documentation** of the implemented UI in Figma
- Make it available through Figma links from the "2.4 UI/UX and screens" section of REQUIREMENTS.md
- Record the current design accurately as a basis for future UI improvements and reviews

---

## Prerequisites

- The target application is running in the local environment
- Playwright MCP is available
- You have a Figma account

---

## Workflow

```
1. Create a capture plan (identify screens and states)
   ↓
2. Operate the application with Playwright MCP and take screenshots of each screen
   ↓
3. Create a Figma file and place the screenshots as frames
   ↓
4. Add Figma links to the "2.4 UI/UX and screens" section of REQUIREMENTS.md
   ↓
5. Delete the screenshot files (do not commit them to git)
```

---

## Step 1: Create a capture plan

From the results of code reading (Phase 1), list the screens and states to capture.

### Screen states to identify

| Category | Example states |
|---------|--------|
| **Initial state** | No data (empty), loading |
| **With data** | 1 item shown, multiple items shown |
| **Form** | Not filled in, filled in, validation error |
| **Modal** | Open (add/edit) |
| **Operation result** | Success toast, delete confirmation dialog |
| **Responsive** | Desktop (1280px), mobile (375px) |

### Plan template

```markdown
## Capture plan: [Feature name]

### Desktop (1280x800)
| # | Screen | State | Steps |
|---|--------|------|---------|
| 1 | List screen | With data | Log in → go to the target page |
| 2 | List screen | No data | Log in as a user without test data |
| 3 | Add modal | Empty form | Click the "Add" button |
| 4 | Add modal | Filled in | Fill in the form fields |
| 5 | Edit modal | Existing data loaded | Click the edit button |
| 6 | Delete confirmation | Dialog shown | Click the delete button |

### Mobile (375x812)
| # | Screen | State | Steps |
|---|--------|------|---------|
| 1 | List screen | With data | (Same as above, change the viewport) |
| 2 | Add modal | Empty form | (Same as above, change the viewport) |
```

---

## Step 2: Take screenshots with Playwright MCP

### Operation rules

Follow "Rules for browser operation with Playwright MCP" ("Playwright MCPでのブラウザ操作ルール") in AGENTS.md / CLAUDE.md:

```
1. Open the browser
2. Log in (as a test user)
3. Go to the target screen
4. Take a screenshot of each state
5. Log out
6. Close the browser
```

### Points for taking screenshots

**1. Set the viewport size explicitly**

```
Desktop: 1280x800
Mobile: 375x812
```

**2. Reproduce the state accurately before capturing**

```
❌ Bad: capture right after opening the page (it may still be loading)
✅ Good: confirm that the data is displayed, then capture
```

**3. Capture the whole screen (full page)**

For long screens that need scrolling, take a full-page screenshot.

**4. Follow a consistent naming convention for file names**

```
{feature}-{screen}-{state}-{viewport}.png

Examples:
dashboard-overview-with-data-desktop.png
dashboard-projects-add-modal-empty-desktop.png
dashboard-projects-list-mobile.png
```

**5. Temporary location for screenshots**

```
docs/<app>/<feature-path>/screenshots/
```

Examples:
```
docs/<app.id>/dashboard/common/screenshots/
docs/<app.id>/dashboard/projects/screenshots/
```

**Delete the screenshots after importing them into Figma and do not commit them to git** (so that data shown on the screens does not remain in the repository).
For details, see "Step 5: Delete the screenshots".

---

## Step 3: Create the Figma file

### Figma file structure

```
Figma file name: <app>-<Feature-Name>
Example: <app.id>-Dashboard-Common

Pages:
├── Desktop (1280px)
│   ├── Frame 1: [Screen - State]
│   ├── Frame 2: [Screen - State]
│   └── ...
└── Mobile (375px)
    ├── Frame 1: [Screen - State]
    └── ...
```

### How to import into Figma

1. Create a new file in Figma
2. Create the "Desktop" and "Mobile" pages
3. Place each screenshot as a frame
4. Set the frame names (include screen + state)
5. Add annotations as needed

### Frame naming convention

```
[Screen] - [State]

Examples:
Overview Tab - With data
Projects Tab - List
Projects - Add modal (empty)
Projects - Add modal (filled in)
Projects - Delete confirmation dialog
```

---

## Step 4: Add entries to REQUIREMENTS.md

Using the onboarding REQUIREMENTS.md as a reference, write in the following format.

### Entry format

```markdown
### 2.4 UI/UX and screens

#### Figma design

**Figma file**: [<file name>](<Figma file URL>)

##### [Screen 1]

- [State A](<Figma file URL>?node-id=<node-id>)
- [State B](<Figma file URL>?node-id=<node-id>)

##### [Screen 2]

- [State A](<Figma file URL>?node-id=<node-id>)
- [State B](<Figma file URL>?node-id=<node-id>)
```

### Example entry (dashboard)

```markdown
### 2.4 UI/UX and screens

#### Figma design

**Figma file**: [<app.id>-Dashboard-Common](https://www.figma.com/design/xxxxx/<app.id>-Dashboard-Common)

##### OverviewTab

- [Results summary](https://www.figma.com/design/xxxxx/<app.id>-Dashboard-Common?node-id=1-2)

##### Tab switching

- [Overview tab (active)](https://www.figma.com/design/xxxxx/<app.id>-Dashboard-Common?node-id=2-2)
- [Projects tab (active)](https://www.figma.com/design/xxxxx/<app.id>-Dashboard-Common?node-id=3-2)

##### WelcomeSection

- [Welcome banner](https://www.figma.com/design/xxxxx/<app.id>-Dashboard-Common?node-id=4-2)
```

### How to get the node-id

1. Select the frame in Figma
2. Right-click → "Copy link"
3. The `node-id=` parameter in the URL is the node-id

---

## Step 5: Delete the screenshots

**Once the screenshots have been imported into Figma, delete them and do not commit them to git** (so that data shown on the screens does not remain in the repository).

### Reasons

- Screenshots are **temporary files** for importing into Figma; Figma is the authority (Single Source of Truth)
- Image files bloat the git repository
- UI updates are managed in Figma

### How to delete

```bash
# After importing into Figma, delete the whole screenshots directory
rm -rf docs/<app>/<feature-path>/screenshots/

# Examples
rm -rf docs/<app.id>/dashboard/common/screenshots/
rm -rf docs/<app.id>/dashboard/projects/screenshots/
```

### When to delete

```
Take screenshots → import into Figma → add node-id links → delete screenshots → commit
```

Delete them after the Figma links are written and you have confirmed that the node-ids are correct. Committing after deletion keeps the screenshots out of the git history.

---

## Checklists

### When planning the capture

```
□ Identified all screens and all states from code reading
□ Created plans for both desktop and mobile
□ Covered the form states (empty/filled in/error)
□ Included the modal and dialog states
```

### When taking screenshots

```
□ Logged in as a test user
□ Set the viewport size correctly
□ Confirmed that the data was displayed before capturing
□ Gave the files names that follow the naming convention
□ Logged out after finishing
```

### When creating Figma

```
□ The file name follows the naming convention
□ Separated the Desktop/Mobile pages
□ Frame names include screen + state
□ Placed all screenshots as frames
```

### When adding entries to REQUIREMENTS.md

```
□ Wrote the Figma file URL
□ Wrote links with node-id for each screen
□ For screens with multiple states, wrote a link for each state
```

### When deleting screenshots

```
□ The import into Figma is complete
□ Confirmed that the node-id links in REQUIREMENTS.md are correct
□ Deleted the screenshots directory
□ Confirmed that no screenshots are included in git staging
```
