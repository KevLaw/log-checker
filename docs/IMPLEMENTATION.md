# Implementation overview

The tool uses four independent stages:

1. discover top-level HTML files;
2. parse recognized checker sections from semantic headings and table headers;
3. group sections into newest-first run units and resolve history per log;
4. print results and atomically write the HTML/CSV output pair.

Clean runs contain one explicit no-issues list. Issue runs contain a Summary
table followed by a Detail table. Only the newest clean list can resolve older
findings. When one unresolved log occurs in multiple older runs, only its newest
historical occurrence contributes counts and messages.

Detail tables may name the log only on the first row. Later blank first cells
inherit the previous nonblank log identity.

The implementation never reads a physical log file and never writes into the
selected source folder.
