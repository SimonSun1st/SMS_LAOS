# SMS-LAOS app tests

In MATLAB, set the current folder to the extracted `SMS-LAOS app` folder and run the following commands to check the file list and its review details.

```matlab
addpath('tests')
review = SMS_LAOS_app_test_review();
assert(review.Passed)
```

All suites listed below generate their own inputs. None requires access to an experimental data set.

| Test | Coverage |
| --- | --- |
| `SMS_LAOS_app_test_review` | Method names in the file list, warning text when selecting a row, and updates when switching files or changing the checked methods. |
| `SMS_LAOS_app_test_batch` | A 48-file sweep, live progress, stopping and resuming work, repeated filenames, and malformed or missing input. |
| `SMS_LAOS_app_test_workflow` | Independent FT and SD settings, shared units, grouped navigation and page snapshots, and invalidation after changes. |
| `SMS_LAOS_app_test_grouped_workflow` | FT + SD → Lissajous → SPP navigation, independent export choices, five export routes with analysis switches off, exact plotted arrays, missing or stale components, and nested-page snapshot restoration. |
| `SMS_LAOS_app_test_units` | Seven input-unit combinations, numerical agreement with the reference routines, and a cycle-trimming boundary case. |
| `SMS_LAOS_app_test_export` | Short method filenames and their original sources, saved results, progress reporting and cancellation before publishing. |
| `SMS_LAOS_app_test_export_workspace` | Folder names for mixed imports, export group visibility, cancellation from the app and a subsequent normalised export. |
| `SMS_LAOS_app_test_export_paths` | Windows drive/UNC filename limits, local temporary writing, MAT round trips, deep destinations and cancellation cleanup. |
| `SMS_LAOS_app_test_normalised` | Physical and normalised coordinates in saved figures and CSVs, shared stress references, zero-reference cases and cancellation. |
| `SMS_LAOS_app_test_preview_export` | Measured waveforms, strain rate, and Lissajous exports. |
| `SMS_LAOS_app_test_lissajous_components` | Reopens individual and overlay figures, compares their lines and CSVs with measured and decomposed arrays, checks short filenames for equal-amplitude inputs, and checks exact file selections and missing or stale SD results. |

The workflow and export suites accept a new output directory as an argument, for example `report = SMS_LAOS_app_test_workflow(tempname);`. Check `report.Passed` for their overall result.
