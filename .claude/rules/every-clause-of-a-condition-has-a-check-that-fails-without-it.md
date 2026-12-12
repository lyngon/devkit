# Every clause of a condition has a check that fails without it

A change that adds or changes a condition removes each clause of the condition in turn, replaces each pattern in it once by one that matches anything, and shows a check that fails each time, and a clause that no check fails for gets a check or is deleted, and a removal or a replacement that no check can fail for, because it changes no outcome or never ends, is listed under "Not verified" in the pull request with the run that showed it.
The graders of an eval case are held the same way to each outcome that breaks their rule, also to a correct fix that breaks it.

Why: in pull request 318 four graders passed five outcomes that their author had not listed, and in the change for issue 323 four clauses of a hook's condition could be removed with every check green after all ten mutants of their author had failed, and nothing fails when a check is proven only on the cases that its author chose.
