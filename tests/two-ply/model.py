"""Independent geometric generators and reference scoring; no timing metrics."""
import chess

SQ = [s for s in range(128) if not s&0x88]
CODES = {1:5,2:17,3:25,4:41,5:57,6:65}
VECTORS = {5:[-16,-15,-17],17:[-31,-14,18,33],25:[-15,-17],41:[-16,1],57:[-1,-16,-15,-17],65:[-1,-16,-15,-17]}


def moves(p,black,attacks=False):
    for b in SQ:
        v = p[b]
        if not v or bool(v&2)!=black:continue
        for delta in VECTORS[v&~2]:
            for step in ([-delta] if v==7 else [delta] if v==5 else [delta,-delta]):
                c = b+step
                while not c&0x88:
                    target = p[c]
                    if attacks:
                        yield b,c
                    else:
                        if target and bool(target&2)==black:break
                        if not v&4 or not ((target^step)&1):yield b,c
                    if target or not v&8:break
                    c += step


def oracle(p,kind,base=92,rankdiv=2,spatial='reference'):
    rows = []
    if kind=='2ply':
        for b,c in moves(p,True):
            q = p.copy();q[c],q[b] = q[b],0
            replies = list(moves(q,False));maximum = max((q[y] for x,y in replies),default=0)
            rows.append(((b,c),126+p[c]-maximum))
    else:
        counts = [0]*128
        for _,c in moves(p,False,True):counts[c] += 1
        for b,c in moves(p,True):
            score = (base+(0 if spatial=='projection' else ((-c)&5))+p[c])&255
            if score<((-counts[b])&255):score = (score+p[b])&255
            if score<((-counts[c])&255):score = (score-p[b])&255
            score = (score+((c>>2) if spatial=='projection' else (c//16)//rankdiv))&255
            rows.append(((b,c),score))
    return max(rows,key=lambda row:row[1]) if rows else None,rows


def from_chess(board):
    p = [0]*128
    for sq,piece in board.piece_map().items():p[(7-chess.square_rank(sq))*16+chess.square_file(sq)] = CODES[piece.piece_type]+(0 if piece.color else 2)
    return p


def notation(move):
    return ''.join(chr(97+s%16)+str(8-s//16) for s in move) if move is not None else None
