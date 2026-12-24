/// Name of the GitHub Actions workflow file that runs the NAT test.
const natRunWorkflow = 'nat-test.yml';

/// Branch whose push event triggers the NAT-test workflow.
const natRunBranch = 'nat-test';

/// Polling attempts while waiting for a freshly triggered run to register.
const natRunPollAttempts = 30;

/// Delay between two polling attempts.
const natRunPollInterval = Duration(seconds: 4);

/// Phases reported by `nat_run`, in order. The step total is derived from
/// this list, so adding a phase only requires adding its title here.
const natRunPhases = <String>[
  'Detect git remote',
  'Push HEAD to trigger branch',
  'Resolve workflow run',
  'Watch run live (gh run watch)',
  'Run + job status',
  'Download artifacts + show peer logs',
];
