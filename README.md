# Ansible Hardening With Drift Check

A CIS-aligned hardening baseline for Rocky Linux 10, the drift detector that
proves the host still matches it, and the OpenSCAP evidence behind both.

This repository is the evidence for the write-up
**[Compliance Baseline Assessment and Configuration Hardening](https://medium.com/@dhosburg/compliance-baseline-assessment-and-configuration-hardening-26713c782dde)**.
The report explains the assessment, the control mapping to NIST SP 800-53r5,
the remediation, and the defects found along the way. This README covers only
what is in the repository and how to run it.

---

## Environment

| Component           | Version                                                                             |
| ------------------- | ----------------------------------------------------------------------------------- |
| OS                  | Rocky Linux 10.2                                                                    |
| OpenSCAP            | 1.4.4                                                                               |
| SCAP Security Guide | 0.1.82-2.el10_2.rocky.1.1.noarch                                                    |
| ansible-core        | 2.21.5                                                                              |
| Profile             | CIS RHEL 10 Benchmark Level 2 - Server (`xccdf_org.ssgproject.content_profile_cis`) |

Single lab host, assessed and remediated locally. Nothing here has been run
against a fleet.

---

## Files

| File                   | What it is                                                                                                                           |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| `site.yml`             | The hardening baseline. 17 tasks: four map to prioritized findings, 13 are supporting baseline items.                                |
| `drift-check.sh`       | Drift detector. Runs the baseline in check mode and reports whether the host still matches it.                                       |
| `results-compare.sh`   | Compares two scan result sets rule by rule, so a remediation claim can be tied to named rules rather than to a change in the totals. |
| `POAM.md`              | The six prioritized findings, their 800-53r5 control mappings, and their current disposition.                                        |
| `report-baseline.html` | OpenSCAP report, pre-remediation scan.                                                                                               |
| `report-after.html`    | OpenSCAP report, post-remediation scan.                                                                                              |
| `index.html`           | A copy of `report-after.html`, served as the GitHub Pages landing page.                                                              |
| `openscap-fix.yml`     | **Generated, reviewed, never executed.** See the warning below.                                                                      |

The XCCDF results XML files (`results-baseline.xml`, `results-after.xml`) were
removed from the repository for size. `results-compare.sh` reads either the XML
or the HTML reports, so it still runs against the two HTML files above.

---

## Warnings — read before running anything

**`openscap-fix.yml` was never executed.** It is the remediation playbook that
`oscap xccdf generate fix` produces from the profile. It is included to show
what the generated output looks like and that it was reviewed rather than
trusted. It is roughly 2 MB of unreviewed remediation covering the entire
profile, including partitioning and cryptographic policy changes. Do not run it.

**`site.yml` changes authentication, audit, firewall, and session behavior.**
Among other things it sets `PermitRootLogin no`, sets `/etc/shadow` and
`/etc/gshadow` to mode `0000`, locks accounts with empty password fields,
restricts the firewall to SSH only, and sets a 900-second shell timeout. Read
it before running it, and run it against a host you can afford to lock
yourself out of.

**Run in check mode first.** `drift-check.sh` runs the baseline with
`--check --diff` and changes nothing, which makes it the safe way to see what
the baseline would do to a given host.

---

## Running it

```bash
# Install the collection the firewall task needs
ansible-galaxy collection install ansible.posix

# See what the baseline would change, without changing it
./drift-check.sh site.yml

# Apply the baseline
ansible-playbook -i "localhost," site.yml -K
```

`drift-check.sh` prompts for the become password (`-K`), so it needs an
interactive terminal. Running it unattended requires a scoped automation
account instead; that limitation is discussed in the report.

### Drift detector exit codes

| Exit | Meaning                                                                 |
| ---- | ----------------------------------------------------------------------- |
| `0`  | Compliant. No task would change.                                        |
| `1`  | Drifted. At least one task would change; the changed tasks are printed. |
| `2`  | Undetermined. The playbook failed, or its output could not be parsed.   |

State `2` exists on purpose. An earlier version of this script treated an
unparseable result as "no drift" and reported a compliant host while drift was
present. A check that cannot tell must say so rather than guess, so the script
now fails closed: any parse failure is an error, not a pass.

### Comparing two scans

```bash
./results-compare.sh report-baseline.html report-after.html
```

---

## Results

439 rules evaluated, 34 not applicable.

| Scan             | Pass | Fail |
| ---------------- | ---- | ---- |
| Baseline         | 194  | 211  |
| Post-remediation | 198  | 207  |

Six rules changed result between the two scans:

| Rule                                           | Baseline | After | Why                                                                                        |
| ---------------------------------------------- | -------- | ----- | ------------------------------------------------------------------------------------------ |
| `sshd_disable_empty_passwords`                 | fail     | pass  | POAM-01, remediated                                                                        |
| `sshd_disable_root_login`                      | fail     | pass  | POAM-003, remediated                                                                       |
| `accounts_password_pam_enforce_root`           | fail     | pass  | POAM-004, remediated                                                                       |
| `accounts_tmout`                               | fail     | pass  | POAM-06, remediated                                                                        |
| `sshd_set_max_auth_tries`                      | fail     | pass  | Not a prioritized finding. Closed as a side effect of `MaxAuthTries 4` in the SSH drop-in. |
| `file_permissions_unauthorized_world_writable` | pass     | fail  | Regression. Not caused by any task in the baseline; cause not established.                 |

Five rules closed and one regressed, which nets to the four-rule improvement in
the totals. Of the six prioritized findings, four closed at the rescan, one
(POAM-005) was fixed after the rescan and verified by other means, and one
(POAM-002) remains open. `POAM.md` has the detail.

---

## What is not here

- Evidence screenshots for the Ansible runs, the drift detection cycle, and the
  control mapping are in the write-up rather than in this repository.
- The control-mapping script and its CSV output are discussed in the write-up.
- Lab 1's scan artifacts other than the two HTML reports above.
