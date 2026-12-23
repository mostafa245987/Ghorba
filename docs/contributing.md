# Working together

Start from a clean checkout. Save uncommitted work on your own branch first.

```sh
git fetch origin
git switch -c feature/your-change origin/team-integration/organized-project
```

Earlier screen branches used main.dart and src at the Git root. Compare their screen files with mobile/lib/src/app before porting changes. Explore lives in app/tabs and Service Detail lives directly in app. Preserve the current onboarding and OTP integration. Keep the earlier branches available for comparison.

Run the [verification commands](../README.md#verify-changes) for your change and review `git diff --cached`. Open a pull request against the organized integration branch with the scope and test results. Coordinate shared storage, API and schema changes with the team.

Keep credentials, private reports, personal contact details, signing files, caches and build output out of Git. Use synthetic fixtures. Preserve accepted migration bytes and coordinate new versioned migrations through the [database workflow](../database/README.md).
