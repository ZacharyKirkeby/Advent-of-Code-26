dnl GNU M4 only. Input definitions establish [ ] quoting.
divert(-1)dnl
changecom()dnl

define([FAIL],[errprint([$1
])m4exit(1)])

define([LAST],[ifelse([$1],[],[0],[substr([$1],decr(len([$1])),1)])])
define([REST],[ifelse([$1],[],[],[substr([$1],0,decr(len([$1])))])])

define([ADD_DIGITS],[ifelse([$1$2],[],[ifelse([$3],[0],[],[$3])],[ADD_STEP([$1],[$2],eval(LAST([$1])+LAST([$2])+$3))])])

define([ADD_STEP],[ADD_DIGITS(REST([$1]),REST([$2]),eval($3/10))[]eval($3%10)])

define([ADD],[ifelse(eval(len([$1])<=9 && len([$2])<=9),1,[eval($1+$2)],[ADD_DIGITS([$1],[$2],0)])])

define([DIGIT_LESS],[ifelse([$1],[$2],[0],[ifelse(substr([$1],0,1),substr([$2],0,1),[DIGIT_LESS(substr([$1],1),substr([$2],1))],[eval(substr([$1],0,1)<substr([$2],0,1))])])])

define([LESS],[ifelse(len([$1]),len([$2]),[ifelse(eval(len([$1])<=9),1,[eval($1<$2)],[DIGIT_LESS([$1],[$2])])],[eval(len([$1])<len([$2]))])])
define([PRESENT],[ifelse([$1],[-1],[0],[1])])
define([BETTER],[ifelse([$2],[-1],[1],[LESS([$1],[$2])])])
define([MUL],[ifelse(eval($2 != 0 && $1 > 2147483647 / $2),1,[FAIL([Dimension exceeds m4 signed integer range])],[eval($1*$2)])])

dnl Recursive macro-based loops.
define([FOR],[pushdef([$1],[$2])_FOR([$1],[$3],[$4])popdef([$1])])
define([_FOR],[ifelse(eval(indir([$1]) <= $2),1,[$3[]define([$1],incr(indir([$1])))_FOR([$1],[$2],[$3])])])


dnl A graph uses integer vertex IDs; coordinates and edges live in macro names.
dnl A new graph gets a new namespace, so temporary graphs cannot alias.

define([SERIAL],[0])

define([NEWGRAPH],[define([SERIAL],incr(SERIAL))define([GN],[0])])

define([X],[indir([gx_]SERIAL[_$1])])
define([Y],[indir([gy_]SERIAL[_$1])])
define([ALIVE],[indir([live_]SERIAL[_$1])])

define([FIND],[ifdef([at_]SERIAL[_$1_$2],[indir([at_]SERIAL[_$1_$2])],[-1])])

define([NODE],[ifelse(FIND($1,$2),-1,[NEWNODE($1,$2)],[FIND($1,$2)])])

define([NEWNODE],[define([at_]SERIAL[_$1_$2],GN)define([gx_]SERIAL[_]GN,[$1])define([gy_]SERIAL[_]GN,[$2])define([live_]SERIAL[_]GN,[1])define([GN],incr(GN))decr(GN)])

dnl Retrieve the distance between two vertices.
define([DIST],[ifdef([d_]SERIAL[_$1_$2],[indir([d_]SERIAL[_$1_$2])],[-1])])

dnl Only replace an edge if the new distance is better.
define([EDGE],[ifelse($1,$2,[],[ifelse(BETTER($3,DIST($1,$2)),1,[define([d_]SERIAL[_$1_$2],[$3])define([d_]SERIAL[_$2_$1],[$3])])])])

define([LINK],[EDGE(NODE($1,$2),NODE($3,$4),$5)])

define([BORDER],[eval(X($1)==0 || Y($1)==0 || X($1)==decr(WIDTH) || Y($1)==decr(WIDTH))])

define([CORNER],[eval((X($1)==0 || X($1)==decr(WIDTH)) && (Y($1)==0 || Y($1)==decr(WIDTH)))])


dnl Eliminate vertex v: replace every pair of incident edges by a shortcut.
dnl This is min-plus graph elimination, not a full-board search.

define([ELIM],[FOR([ei],0,decr(GN),[ifelse(eval(ALIVE(ei) && PRESENT(DIST($1,ei))),1,[FOR([ej],incr(ei),decr(GN),[ifelse(eval(ALIVE(ej) && PRESENT(DIST($1,ej))),1,[EDGE(ei,ej,ADD(DIST($1,ei),DIST($1,ej)))])])])])define([live_]SERIAL[_$1],[0])])

dnl Remove all internal vertices while preserving the boundary.
define([REDUCE],[FOR([v],0,decr(GN),[ifelse(BORDER(v),0,[ELIM(v)])])])


dnl Summary records: sparse weighted boundary graph + isolated corner ports.

define([SAVE_EDGE],[define([sx_]$1[_$2_]SN,X($3))define([sy_]$1[_$2_]SN,Y($3))define([tx_]$1[_$2_]SN,X($4))define([ty_]$1[_$2_]SN,Y($4))define([sw_]$1[_$2_]SN,DIST($3,$4))define([SN],incr(SN))])

define([SAVE_CORNER],[ifelse(FIND($3,$4),-1,[],[define([corner_$1_$2_$5],[1])])])

define([SAVE],[define([SN],[0])FOR([si],0,decr(GN),[ifelse(ALIVE(si),1,[FOR([sj],incr(si),decr(GN),[ifelse(eval(ALIVE(sj) && PRESENT(DIST(si,sj))),1,[SAVE_EDGE($1,$2,si,sj)])])])])define([sc_$1_$2],SN)
SAVE_CORNER($1,$2,0,0,0)SAVE_CORNER($1,$2,decr(WIDTH),0,1)SAVE_CORNER($1,$2,0,decr(WIDTH),2)SAVE_CORNER($1,$2,decr(WIDTH),decr(WIDTH),3)])

define([GET],[indir([$1_$2_$3_$4])])


dnl Construct the base graph from the mundane room schematic.

define([OPEN],[ifelse(substr(indir([mundane_$1_$3]),$2,1),[.],[1],[0])])

define([BASE],[NEWGRAPH[]define([WIDTH],MSIZE)

FOR([by],0,decr(WIDTH),[FOR([bx],0,decr(WIDTH),[ifelse(OPEN($1,bx,by),1,[

discard(NODE(bx,by))

ifelse(eval(bx+1<WIDTH),1,[ifelse(OPEN($1,incr(bx),by),1,[LINK(bx,by,incr(bx),by,1)])])

ifelse(eval(by+1<WIDTH),1,[ifelse(OPEN($1,bx,incr(by)),1,[LINK(bx,by,bx,incr(by),1)])])

])])])

REDUCE[]SAVE($1,0)])

define([discard],[])


dnl Copy an existing summary into a child slot.
dnl No geometry below it is expanded.

define([IMPORT],[FOR([se],0,decr(indir([sc_$1_$2])),[LINK(eval($3+GET([sx],$1,$2,se)),eval($4+GET([sy],$1,$2,se)),eval($3+GET([tx],$1,$2,se)),eval($4+GET([ty],$1,$2,se)),GET([sw],$1,$2,se))])

ifdef([corner_$1_$2_0],[discard(NODE($3,$4))])
ifdef([corner_$1_$2_1],[discard(NODE(eval($3+$5-1),$4))])
ifdef([corner_$1_$2_2],[discard(NODE($3,eval($4+$5-1)))])
ifdef([corner_$1_$2_3],[discard(NODE(eval($3+$5-1),eval($4+$5-1)))])])


dnl Connect adjacent child rooms.

define([JOIN],[ifelse($2,-1,[],[EDGE($1,$2,1)])])


dnl Compose a larger recursive room using previously computed summaries.

define([COMPOSE],[NEWGRAPH[]define([WIDTH],MUL($3,RSIZE))

FOR([cy],0,decr(RSIZE),[FOR([cx],0,decr(RSIZE),[IMPORT(indir([child_$1_]cx[_]cy),decr($2),eval(cx*$3),eval(cy*$3),$3)])])

dnl Only adjacent tiles on a child seam are connected.

FOR([jv],0,decr(GN),[

ifelse(eval(X(jv)%$3==$3-1),1,[JOIN(jv,FIND(incr(X(jv)),Y(jv)))])

ifelse(eval(Y(jv)%$3==$3-1),1,[JOIN(jv,FIND(X(jv),incr(Y(jv))))])

])

REDUCE[]SAVE($1,$2)])


dnl Main computation.
dnl Build the base summaries, then recursively compose larger summaries.

define([RUN],[define([PW],MSIZE)

FOR([room],0,decr(ROOMS),[BASE(room)])

FOR([depth],1,$1,[FOR([room],0,decr(ROOMS),[COMPOSE(room,depth,PW)])define([PW],MUL(PW,RSIZE))])


dnl Query shortest path: add a zero-cost super-source and super-sink.
dnl Eliminate every real vertex. The remaining edge is the answer.

NEWGRAPH[]define([WIDTH],PW)

IMPORT(ROOT,$1,0,0,PW)

define([REALN],GN)

define([SOURCE],NODE(-1,0))
define([SINK],NODE(-2,0))

FOR([rv],0,decr(REALN),[
    ifelse(X(rv),0,[EDGE(SOURCE,rv,0)])
    ifelse(X(rv),decr(PW),[EDGE(SINK,rv,0)])
])

FOR([rv],0,decr(REALN),[ELIM(rv)])

define([ANSWER],DIST(SOURCE,SINK))

ifelse(ANSWER,-1,[FAIL([No path across workshop])])])


dnl Execute the solver.

ifdef([EXPANSIONS],[],[define([EXPANSIONS],[8])])

RUN(incr(EXPANSIONS))

divert(0)dnl
Part 1: ANSWER