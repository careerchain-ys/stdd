<!-- translation-of: SECURITY.md sha256:b491b39ca50d75097c43d358134a27416c2d737d1371b5de3dde336cc0c4c104 -->
> This is a translation. The Japanese original is [SECURITY.md](./SECURITY.md).

# Security policy

Thank you for finding a security vulnerability in the stdd project. This document defines how to report vulnerabilities, the response SLA, and the supported versions.

---

## Supported versions

Within the latest major version, the **latest minor and the previous minor** are supported.

| Version                                                 | Support status   |
| ------------------------------------------------------- | ---------------- |
| The latest and previous minors of the latest major      | ✅ Supported     |
| Older minors than those, and earlier majors             | ❌ Not supported |

You can check the latest version at [`@careerchain/stdd` on npm](https://www.npmjs.com/package/@careerchain/stdd).

---

## How to report a vulnerability

**Do not report vulnerabilities in public issues.** A fix must be distributed before the vulnerability is used in an attack.

### Recommended: GitHub Private Vulnerability Reporting

Use the standard GitHub flow below. Your report is kept in a private area that only the maintainers can view.

1. Open the **Security** tab of the repository
2. Click **Report a vulnerability**
3. Fill in the reproduction steps, the expected scope of impact, and a PoC (if you have one), then submit

### If you need an alternative

If you cannot use the route above, for example because you do not have a GitHub account, contact the maintainers and we will tell you another way to reach us.

### Information to include in the report

- The affected skill / agent / hook / CLI command / package
- Reproduction steps (ideally a minimized PoC)
- Expected impact (information disclosure / arbitrary code execution / privilege escalation / DoS, etc.)
- Your contact information (for follow-up)
- When you would like to disclose it (your preferred date for CVD: Coordinated Vulnerability Disclosure)

---

## Response SLA (targets)

The stdd project is run by volunteer maintainers. The following are best-effort targets, not a guaranteed SLA.

| Event                                | Target period          |
| ------------------------------------ | ---------------------- |
| First response (acknowledgment)      | 5 business days        |
| Triage completed (severity assessed) | 14 days                |
| Fix released (High / Critical)       | 90 days                |
| Fix released (Medium or lower)       | The next minor release |

Severity is assessed with reference to CVSS v3.1.

---

## Disclosure policy

- Until a fix is released, the report is treated as **confidential**
- After a fix is released, we publish a **public advisory** in GitHub Security Advisories with the reporter's consent
- If you would like to be credited as the reporter, let us know when you report

---

## Out of scope

The following are outside the scope of this policy.

- Vulnerabilities caused by configuration mistakes in the user's project, such as in `.stdd.config.yml`
- Vulnerabilities in plugins / skills / agents that users added themselves
- Vulnerabilities in the AI agents themselves (Claude Code, etc.) → report them to the provider of the agent
- Vulnerabilities in third-party dependencies (npm packages, etc.) → report them to the project concerned, and if this project is affected, share them with us for reference as well

---

## References

- [CVD guidelines (CERT/CC)](https://vuls.cert.org/confluence/display/CVD/Guidelines+and+Practices+for+Multi-Party+CVD)
- [CVSS v3.1](https://www.first.org/cvss/v3.1/specification-document)
