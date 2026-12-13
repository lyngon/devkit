# A claim about a read says no more than was printed

A sentence in a work trace, a pull request, an issue or a reply that says an output, a file or a diff was read claims no more of it than was printed to its writer.
A print through a filter, such as `head`, `tail`, `grep`, `cut` or a line range, is named as the part that it is, and "whole" and "end to end" are kept for a print without one.

Why: in pull request 326 a work trace said that a program was read end to end after 596 of its 1,197 lines were printed, and in pull request 346 a lead wrote three times that it had read whole what it had printed in part, once of five outputs of which it had printed two whole and of six of which it had printed none whole, once of a page that it had printed without 15 lines, 12 of which the change had added, and once of outputs that it had printed with every line cut at 240 characters, and nothing fails when a sentence claims more of a read than was printed.
