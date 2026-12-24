# The `brain` command (docs/brain-command.md), built from this repository. The build runs its tests.
{ buildGoModule, git }:
buildGoModule {
  pname = "brain";
  version = "0.1.0";
  src = ../brain;
  vendorHash = null; # no dependencies
  nativeCheckInputs = [ git ];

  meta = {
    description = "Finds, proposes and saves notes in the Brain";
    mainProgram = "brain";
  };
}
