# A brief states as fact only what its writer read

A brief for a delegate states a fact about the tree, a tool or a record only when its writer has read that fact, before the brief is sent, in the file or the output that shows it.
A fact that the writer has only from another text is given as what that text says, with the text named.

Why: in pull request 344 a lead wrote "The test harness has bash and coreutils only" into a brief without reading the wrapper in `devenv.nix` that declares jq, and the delegates compared the hook's JSON with literals that they had escaped by hand, and in pull request 354 a lead wrote into a brief, on the word of a review note and with nothing measured, that the devkit's own text uses no serial comma, and the delegate wrote that sentence into the record of an upstream while `INTENT.md` and `README.md` use one, and nothing fails when a brief states what its writer did not read.
