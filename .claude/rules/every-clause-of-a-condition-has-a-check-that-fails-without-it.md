# Every clause of a condition has a check that fails without it

A change that adds or changes a condition removes each clause of it in turn, replaces each pattern in it once by one that matches anything, and shows a check that fails each time, where a clause is each operand of a test such as `[[ ]]`, each pattern of a `case`, each alternative or optional part of a regular expression, and each default operator such as `:-` or `-`, which is a condition written short.
A clause that no check fails for gets a check or is deleted, a removal or a replacement that no check can fail for, because it changes no outcome or never ends, is listed under "Not verified" in the pull request with the run that showed it, and the graders of an eval case are held the same way to each outcome that breaks their rule, also to a correct fix that breaks it.

Why: a clause that no check fails for breaks unseen in a later change, and nothing fails when a check is proven only on the cases that its author chose.
