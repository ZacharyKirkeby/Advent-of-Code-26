dnl GNU M4 only. Input definitions establish [ ] quoting.
divert(-1)dnl
changecom()dnl

define([FAIL],[errprint([$1
])m4exit(1)])


dnl Arbitrary-precision decimal arithmetic.
dnl Apparently we need to implement our own math inside a macro processor.

define([LAST],[ifelse([$1],[],[0],[substr([$1],decr(len([$1])),1)])])
define([REST],[ifelse([$1],[],[],[substr([$1],0,decr(len([$1])))])])

dnl Addition with carry.
define([ADD_DIGITS],[ifelse([$1$2],[],[ifelse([$3],[0],[],[$3])],[ADD_STEP([$1],[$2],eval(LAST([$1])+LAST([$2])+$3))])])

define([ADD_STEP],[ADD_DIGITS(REST([$1]),REST([$2]),eval($3/10))[]eval($3%10)])

dnl Native arithmetic is safe for two operands of at most nine digits.
define([ADD],[ifelse(eval(len([$1])<=9 && len([$2])<=9),1,[eval($1+$2)],[ADD_DIGITS([$1],[$2],0)])])


dnl Arbitrary-precision comparison.
dnl Compare lengths, then individual digits.

define([DIGIT_LESS],[ifelse([$1],[$2],[0],[ifelse(substr([$1],0,1),substr([$2],0,1),[DIGIT_LESS(substr([$1],1),substr([$2],1))],[eval(substr([$1],0,1)<substr([$2],0,1))])])])

define([LESS],[ifelse(len([$1]),len([$2]),[ifelse(eval(len([$1])<=9),1,[eval($1<$2)],[DIGIT_LESS([$1],[$2])])],[eval(len([$1])<len([$2]))])])


dnl -1 represents a nonexistent edge.
define([PRESENT],[ifelse([$1],[-1],[0],[1])])
define([BETTER],[ifelse([$2],[-1],[1],[LESS([$1],[$2])])])


dnl Arbitrary-precision decrement.
dnl Borrow recursively when the last digit is zero.
dnl Input must be positive.

define([DEC],[ifelse(eval(len([$1])<=9),1,[decr($1)],[ifelse(LAST([$1]),0,[DEC(REST([$1]))[]9],[REST([$1])[]decr(LAST([$1]))])])])


dnl Multiplication through repeated addition.
dnl The first operand can be arbitrarily large.
dnl The second operand is a small room index or room count.

define([MUL],[ifelse([$2],[0],[0],[ADD([$1],MUL([$1],decr($2)))])])


dnl Recursive macro-based loops.
dnl Only small counters and graph vertex IDs use native integers.

define([FOR],[pushdef([$1],[$2])_FOR([$1],[$3],[$4])popdef([$1])])

define([_FOR],[ifelse(eval(indir([$1]) <= $2),1,[$3[]define([$1],incr(indir([$1])))_FOR([$1],[$2],[$3])])])


dnl A graph uses integer vertex IDs.
dnl Coordinates and edges live in macro names.
dnl Each graph gets a separate namespace.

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


dnl Replace an edge only if the new distance improves it.

define([EDGE],[ifelse($1,$2,[],[ifelse(BETTER($3,DIST($1,$2)),1,[define([d_]SERIAL[_$1_$2],[$3])define([d_]SERIAL[_$2_$1],[$3])])])])

define([LINK],[EDGE(NODE($1,$2),NODE($3,$4),$5)])


dnl Boundary detection through string equality.
dnl LIMIT is the largest coordinate in the current room.

define([BORDER],[ifelse(X($1),0,1,Y($1),0,1,X($1),LIMIT,1,Y($1),LIMIT,1,0)])


dnl Eliminate a vertex by replacing pairs of incident edges with shortcuts.
dnl This is min-plus graph elimination, not a full-board search.

define([ELIM],[FOR([ei],0,decr(GN),[ifelse(eval(ALIVE(ei) && PRESENT(DIST($1,ei))),1,[FOR([ej],incr(ei),decr(GN),[ifelse(eval(ALIVE(ej) && PRESENT(DIST($1,ej))),1,[EDGE(ei,ej,ADD(DIST($1,ei),DIST($1,ej)))])])])])define([live_]SERIAL[_$1],[0])])


dnl Remove internal vertices while preserving the boundary.

define([REDUCE],[FOR([v],0,decr(GN),[ifelse(BORDER(v),0,[ELIM(v)])])])


dnl Summary records: sparse weighted boundary graph and isolated corners.

define([SAVE_EDGE],[define([sx_]$1[_$2_]SN,X($3))define([sy_]$1[_$2_]SN,Y($3))define([tx_]$1[_$2_]SN,X($4))define([ty_]$1[_$2_]SN,Y($4))define([sw_]$1[_$2_]SN,DIST($3,$4))define([SN],incr(SN))])

define([SAVE_CORNER],[ifelse(FIND($3,$4),-1,[],[define([corner_$1_$2_$5],[1])])])

define([SAVE],[define([SN],[0])FOR([si],0,decr(GN),[ifelse(ALIVE(si),1,[FOR([sj],incr(si),decr(GN),[ifelse(eval(ALIVE(sj) && PRESENT(DIST(si,sj))),1,[SAVE_EDGE($1,$2,si,sj)])])])])define([sc_$1_$2],SN)

SAVE_CORNER($1,$2,0,0,0)
SAVE_CORNER($1,$2,LIMIT,0,1)
SAVE_CORNER($1,$2,0,LIMIT,2)
SAVE_CORNER($1,$2,LIMIT,LIMIT,3)])

define([GET],[indir([$1_$2_$3_$4])])


dnl Construct the base graph from the mundane room schematic.
dnl Native arithmetic is fine here because this is the physical input grid.

define([OPEN],[ifelse(substr(indir([mundane_$1_$3]),$2,1),[.],[1],[0])])

define([BASE],[NEWGRAPH[]define([WIDTH],MSIZE)define([LIMIT],DEC(WIDTH))

FOR([by],0,decr(WIDTH),[
    FOR([bx],0,decr(WIDTH),[
        ifelse(OPEN($1,bx,by),1,[

            discard(NODE(bx,by))

            ifelse(eval(bx+1<WIDTH),1,[
                ifelse(OPEN($1,incr(bx),by),1,[
                    LINK(bx,by,incr(bx),by,1)
                ])
            ])

            ifelse(eval(by+1<WIDTH),1,[
                ifelse(OPEN($1,bx,incr(by)),1,[
                    LINK(bx,by,bx,incr(by),1)
                ])
            ])

        ])
    ])
])

REDUCE[]SAVE($1,0)])

define([discard],[])


dnl Copy an existing summary into a child slot.
dnl Coordinate translation uses arbitrary-precision addition.
dnl No geometry below the child is expanded.

define([IMPORT],[FOR([se],0,decr(indir([sc_$1_$2])),[
    LINK(ADD($3,GET([sx],$1,$2,se)),ADD($4,GET([sy],$1,$2,se)),ADD($3,GET([tx],$1,$2,se)),ADD($4,GET([ty],$1,$2,se)),GET([sw],$1,$2,se))
])

ifdef([corner_$1_$2_0],[discard(NODE($3,$4))])

ifdef([corner_$1_$2_1],[discard(NODE(ADD($3,DEC($5)),$4))])

ifdef([corner_$1_$2_2],[discard(NODE($3,ADD($4,DEC($5))))])

ifdef([corner_$1_$2_3],[discard(NODE(ADD($3,DEC($5)),ADD($4,DEC($5))))])])


dnl Connect adjacent child rooms.

define([JOIN],[ifelse($2,-1,[],[EDGE($1,$2,1)])])


dnl Compose a larger recursive room from previously computed summaries.

define([COMPOSE],[NEWGRAPH[]define([WIDTH],MUL($3,RSIZE))define([LIMIT],DEC(WIDTH))

FOR([cy],0,decr(RSIZE),[
    FOR([cx],0,decr(RSIZE),[
        IMPORT(indir([child_$1_]cx[_]cy),decr($2),MUL($3,cx),MUL($3,cy),$3)
    ])
])


dnl Mark internal seam coordinates.
dnl Instead of modulo arithmetic, define a macro for every seam.
dnl A seam exists at child_width * index - 1.

FOR([sv],1,decr(RSIZE),[
    define([seam_]SERIAL[_]DEC(MUL($3,sv)),[1])
])


dnl Check whether a vertex is on a seam by checking macro existence.

FOR([jv],0,decr(GN),[

    ifdef([seam_]SERIAL[_]X(jv),[
        JOIN(jv,FIND(ADD(X(jv),1),Y(jv)))
    ])

    ifdef([seam_]SERIAL[_]Y(jv),[
        JOIN(jv,FIND(X(jv),ADD(Y(jv),1)))
    ])

])

REDUCE[]SAVE($1,$2)])


dnl Main computation.
dnl Construct the base summaries and repeatedly compose larger rooms.

define([RUN],[define([PW],MSIZE)

FOR([room],0,decr(ROOMS),[
    BASE(room)
])

FOR([depth],1,$1,[

    FOR([room],0,decr(ROOMS),[
        COMPOSE(room,depth,PW)
    ])

    define([PW],MUL(PW,RSIZE))

])


dnl Add a zero-cost super-source and super-sink.
dnl Eliminate all real vertices and recover the shortest path.

NEWGRAPH[]define([WIDTH],PW)define([LIMIT],DEC(WIDTH))

IMPORT(ROOT,$1,0,0,PW)

define([REALN],GN)

define([SOURCE],NODE(-1,0))
define([SINK],NODE(-2,0))

FOR([rv],0,decr(REALN),[

    ifelse(X(rv),0,[
        EDGE(SOURCE,rv,0)
    ])

    ifelse(X(rv),LIMIT,[
        EDGE(SINK,rv,0)
    ])

])

FOR([rv],0,decr(REALN),[
    ELIM(rv)
])

define([ANSWER],DIST(SOURCE,SINK))

ifelse(ANSWER,-1,[FAIL([No path across workshop])])])


dnl Execute the solver.

ifdef([EXPANSIONS],[],[define([EXPANSIONS],[8])])

RUN(incr(EXPANSIONS))

divert(0)dnl
Part 1: ANSWER