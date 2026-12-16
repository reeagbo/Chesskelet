from pathlib import Path
import json
import random
import chess
from skoolkit.snapshot import Snapshot
import z80
from model import SQ,CODES,from_chess,notation
ROOT=Path(__file__).resolve().parent
BUILD=ROOT/"build"
INFO={}
SY={}
BOOTS={}
BINARIES={}
ACTIVE=[]

def save_records(filename,records):
    path = BUILD/filename
    old = json.loads(path.read_text()) if path.exists() else []
    merged = {(x['name'],x.get('split')):x for x in old}
    merged.update({(x['name'],x.get('split')):x for x in records})
    path.write_text(json.dumps(list(merged.values()),indent=2)+'\n')


def run_to(m,target,irq=False,requests=None):
    m.set_breakpoint(target)
    for _ in range(20000):
        # This is solely an emulator fuel limit to bound erroneous runs.
        # Its consumption is never read, accumulated or reported.
        m.ticks_to_stop = 1_000_000
        m.run()
        if m.pc==target:
            m.clear_breakpoint(target)
            return
        if irq:
            pc = m.pc;m.on_handle_active_int()
            if requests is not None:requests[0] += m.pc==0x38 and pc!=0x38
    raise AssertionError(('bounded execution did not reach target',hex(m.pc),hex(target)))


def enable_irq(m):
    pc = m.pc;m.set_memory_block(0xf100,b'\xfb\0\0');m.pc = 0xf100
    run_to(m,0xf102);m.pc = pc
    assert m.iff1 and m.iff2


def machine(name,loaded=False):
    m = z80.Z80Machine();m.set_memory_block(0,BOOTS[name]);m.set_memory_block(0x7f00,BINARIES[name])
    m.iy = 0x5c3a;m.sp = 0x7ee8;m.memory[0x7ee8:0x7eea] = b'\x2b\x2d'
    m.set_input_callback(lambda port:255)
    if loaded:
        snap = Snapshot.get(str(BUILD/name/'loaded.z80'))
        m.set_memory_block(0x4000,bytes(snap.ram()))
        for reg,val in {'a':snap.a,'f':snap.f,'bc':snap.bc,'de':snap.de,'hl':snap.hl,'alt_a':snap.a2,'alt_f':snap.f2,'alt_bc':snap.bc2,'alt_de':snap.de2,'alt_hl':snap.hl2,'ix':snap.ix,'iy':snap.iy,'sp':snap.sp,'pc':snap.pc,'i':snap.i,'r':snap.r}.items():setattr(m,reg,val)
        enable_irq(m)
    return m


def set_board(m,p):
    for s in SQ:m.memory[0x7f00+s] = p[s]


def board(m):
    return [int(m.memory[0x7f00+s]) if s in SQ else 0 for s in range(128)]


def enter(m,name,text):
    sy = SY[name]
    for i,ch in enumerate(text):
        assert m.pc==sy['wailoo']
        m.memory[0x5c08] = ord(ch)
        if INFO[name]['ROM_keyboard']:m.memory[0x5c3b] |= 32
        run_to(m,sy['savkey']);assert m.a==ord(ch)
        run_to(m,sy['wailoo'] if i<3 else sy['aftmov'])
    return m.bc


def physical(m,name):
    sy = SY[name];keymap = {}
    for row,group in enumerate([list('!zxcv'),list('asdfg'),list('qwert'),list('12345'),list('09876'),list('poiuy'),list('@lkjh'),list(' #mnb')]):
        for col,key in enumerate(group):keymap[key] = row,col
    current = [None]
    def read(port):
        if current[0] is None:return 255
        row,col = keymap[current[0]]
        return 255&~(1<<col) if not (port>>(8+row))&1 else 255
    m.set_input_callback(read)
    def irq():
        pc = m.pc;m.on_handle_active_int();assert m.pc==0x38
        run_to(m,pc)
    for i,key in enumerate('e2e4'):
        current[0] = None
        for _ in range(6):irq()
        current[0] = key;irq();assert m.memory[0x5c08]==ord(key)
        run_to(m,sy['savkey']);assert m.a==ord(key)
        current[0] = None;run_to(m,sy['wailoo'] if i<3 else sy['aftmov'])
    assert m.bc==0x6444


def round_tests():
    reports = []
    for name in ACTIVE:
        sy = SY[name];m = machine(name,True);assert board(m)==from_chess(chess.Board())
        physical(machine(name,True),name)
        rounds = [];rng = random.Random(2031)
        for number in range(12):
            p = board(m);b = chess.Board.empty();b.turn = chess.WHITE
            for sq in SQ:
                if p[sq]:b.set_piece_at(chess.square(sq%16,7-sq//16),chess.Piece({v:k for k,v in CODES.items()}[p[sq]&~2],not bool(p[sq]&2)))
            choices = [x for x in b.legal_moves if not x.promotion and not b.is_castling(x) and not b.is_en_passant(x) and b.piece_type_at(x.to_square)!=chess.KING]
            rng.shuffle(choices);preferred = chess.Move.from_uci('e2e4' if number==0 else 'g1f3');choices.sort(key=lambda x:x!=preferred)
            for white in choices:
                source,target = [(7-chess.square_rank(sq))*16+chess.square_file(sq) for sq in [white.from_square,white.to_square]]
                q = p.copy();q[target],q[source] = q[source],0
                ref,_ = score(q,name)
                if ref and q[ref[0][1]]!=65:break
            else:raise AssertionError((name,number,'no nonterminal test continuation'))
            assert enter(m,name,white.uci())==source*256+target
            run_to(m,sy['befmov']);assert board(m)==q
            run_to(m,sy['aftmov']);black = m.b,m.c;assert black==ref[0]
            q[black[1]],q[black[0]] = q[black[0]],0
            run_to(m,sy['wailoo']);assert board(m)==q and m.iy==0x5c3a and m.iff1
            render = machine(name);set_board(render,q)
            if INFO[name]['kind']=='2ply':render.memory[0x7f7f] = 0
            render.pc = sy['befmov'];run_to(render,sy['evasta'])
            assert bytes(m.memory[0x4000:0x5b00])==bytes(render.memory[0x4000:0x5b00]),(name,'board drawing')
            rounds.append([white.uci(),notation(black)])
        irq_total = 0
        records = json.loads((ROOT/'datasets/development.json').read_text())
        for item in records[:20]:
            ref,_ = score(item['board'],name);actual = search(item['board'],name,True)
            assert actual['move']==ref[0] and actual['score']==ref[1]
            irq_total += actual['IRQs_accepted']
        assert irq_total>0
        for side,fen,text in [('white','k7/8/8/8/8/8/8/R6K','a1a8'),('black','r6k/8/8/8/8/8/8/K7',None)]:
            q = machine(name,True);set_board(q,from_chess(chess.Board(fen+' w - - 0 1')))
            sp = q.sp;ret = int.from_bytes(q.memory[sp:sp+2],'little')
            if text:enter(q,name,text)
            else:
                if INFO[name]['kind']=='2ply':q.memory[0x7f7f] = 1
                q.pc = sy['befmov'];run_to(q,sy['aftmov'])
                assert q.memory[0x7f00+q.c]==65
            run_to(q,ret);assert q.sp==sp+2 and q.iy==0x5c3a
        if INFO[name]['kind']=='2ply':
            q = machine(name,True);p = [0]*128;p[0x70] = 65;set_board(q,p)
            q.memory[0x7f7f] = 1;q.pc = sy['befmov'];sp = q.sp;ret = int.from_bytes(q.memory[sp:sp+2],'little')
            run_to(q,ret);assert q.sp==sp+2 and board(q)==p
        reports.append(dict(name=name,loaded_TAP=True,full_rounds=rounds,board_and_screen_match=True,input_echo_preserved=True,physical_ROM_keyboard=True,IRQ_positions=20,IRQs_accepted=irq_total,real_king_capture_returns=['white','black'],empty_root_return_checked=INFO[name]['kind']=='2ply'))
        print('TAP/physical keyboard/12 rounds/IRQ20/king returns',name,'OK',flush=True)
    save_records('playback-results.json',reports)

