"""Behavioral equivalence of independent byte reductions; no timing metrics."""
from pathlib import Path
import argparse
import importlib.util
import inspect
import json
import re
import sys

ROOT=Path(__file__).resolve().parent
WORK=ROOT.parent
import harness as h
import skoolkit
from model import SQ,notation

PROFILES=json.loads((ROOT/'build/size-results.json').read_text())
INFO={r['name']:r for r in PROFILES}
ACTIVE=['base127','frontera','ambas']
VECTORS={5:[-16,-15,-17],17:[-31,-14,18,33],25:[-15,-17],41:[-16,1],57:[-1,-16,-15,-17],65:[-1,-16,-15,-17]}


def symbols(path):
    return {k:int(v,16) for k,v in re.findall(r'^(\w+)\s+EQU\s+([0-9A-F]+)H',path.read_text(),re.M)}


def setup():
    for r in PROFILES:
        name=r['name'];folder=ROOT/'build'/name
        h.INFO[name]=r;h.SY[name]=symbols(folder/'program.sym')
        h.BOOTS[name]=(Path(skoolkit.__file__).parent/'resources/48.rom').read_bytes()+(folder/'boot.ram').read_bytes();h.BINARIES[name]=(folder/'program.bin').read_bytes()
    h.BUILD=ROOT/'build';h.ACTIVE=ACTIVE;h.score=score;h.search=simple_search
    source=inspect.getsource(h.round_tests)
    assert source.count('memory[0x7f7f] = 1')==2
    exec(source.replace('memory[0x7f7f] = 1','memory[0x7f7f] = 255'),h.__dict__)


def moves(board,black):
    for b in SQ:
        piece=board[b]
        if not piece or bool(piece&2)!=black:continue
        for delta in VECTORS[piece&~2]:
            delta=-delta if black else delta
            for step in ([delta] if piece&4 else [delta,-delta]):
                c=b+step
                while not c&0x88:
                    victim=board[c]
                    if victim and bool(victim&2)==black:break
                    if not piece&4 or not ((victim^step)&1):yield b,c
                    if victim or not piece&8:break
                    c+=step


def field(c):return (c^(c>>1))&3


def score(board,name):
    rows=[]
    for b,c in moves(board,True):
        q=board.copy();q[c],q[b]=q[b],0
        maximum=max((q[y] for x,y in moves(q,False)),default=0)
        rows.append(((b,c),126+INFO[name]['score_offset']+board[c]-maximum+field(c)))
    return max(rows,key=lambda r:r[1]) if rows else None,rows


def root_start(board,name,irq=False):
    m=h.machine(name);sy=h.SY[name];h.set_board(m,board)
    m.memory[0x7f7f]=255;m.pc=sy['befmov']
    if irq:h.enable_irq(m)
    protected=(bytes(m.memory[0x7f00:0x8000]),bytes(m.memory[0x8200:0x8244]),
               bytes(m.memory[sy['creboa']:sy['codeend']]))
    h.run_to(m,sy['evasta'],irq)
    raw=bytes(m.memory[m.sp:0x7ee8]);assert len(raw)%2==0
    words=[int.from_bytes(raw[i:i+2],'little') for i in range(0,len(raw),2)]
    return m,words,protected


def preserved(m,name,board,protected):
    page,chars,code=protected;expected=bytearray(page);expected[0x7f]=m.memory[0x7f7f]
    sy=h.SY[name]
    assert h.board(m)==board and m.sp==0x7ee8 and m.iy==0x5c3a
    assert int.from_bytes(m.memory[m.sp:m.sp+2],'little')==0x2d2b
    assert bytes(m.memory[0x7f00:0x8000])==bytes(expected)
    assert bytes(m.memory[0x8200:0x8244])==chars
    assert bytes(m.memory[sy['creboa']:sy['codeend']])==code


def traced_search(board,name,rows):
    m,words,protected=root_start(board,name);sy=h.SY[name]
    assert words==[256*b+c for (b,c),value in reversed(rows)],(name,'root list')
    values=dict(rows);children=replies=checks=0
    while not m.memory[m.sp]&0x88:
        c,b=m.memory[m.sp:m.sp+2]
        h.run_to(m,sy['descend']);assert (m.b,m.c)==(b,c) and m.a==0
        q=board.copy();q[c],q[b]=q[b],0
        assert h.board(m)==q
        parent_ix=m.ix
        expected=list(moves(q,False));maximum=max((q[y] for x,y in expected),default=0)
        h.run_to(m,sy['evasta'])
        cursor=m.sp;actual=[]
        while not m.memory[cursor]&0x88:
            actual.append(int.from_bytes(m.memory[cursor:cursor+2],'little'));cursor+=2
            assert cursor<0x7ee8
        assert actual==[256*x+y for x,y in reversed(expected)],(name,'reply list',b,c)
        word=int.from_bytes(m.memory[cursor:cursor+2],'little')
        if INFO[name]['marker_HL']:
            assert word==0x7f7f
            assert int.from_bytes(m.memory[cursor+2:cursor+4],'little')==256*b+c
            cursor+=2
        else:assert word==256*b+(c|128)
        assert int.from_bytes(m.memory[cursor+2:cursor+4],'little')==parent_ix
        assert int.from_bytes(m.memory[cursor+4:cursor+6],'little')==256*board[b]+board[c]
        h.run_to(m,sy['ascend'])
        assert m.a==((field(c)-maximum-1+INFO[name]['score_offset'])&255)
        h.run_to(m,sy['scored'])
        assert m.a==values[(b,c)] and h.board(m)==board,(name,'parent score',b,c,m.a,values[(b,c)])
        checks+=1;children+=1;replies+=len(expected)
        h.run_to(m,sy['evasta'])
    h.run_to(m,sy['evaexi']);assert m.d==0x82
    preserved(m,name,board,protected)
    return dict(move=(m.ix>>8,m.ix&255) if m.e else None,score=m.e,
                root_words=len(words),reply_words=replies,child_lists=children,scores=checks)


def simple_search(board,name,irq=False):
    m,words,protected=root_start(board,name,irq);sy=h.SY[name];interrupts=[0]
    h.run_to(m,sy['evaexi'],irq,interrupts)
    preserved(m,name,board,protected)
    return dict(move=(m.ix>>8,m.ix&255) if m.e else None,score=m.e,words=words,IRQs_accepted=interrupts[0])


def scalar():
    reports=[]
    for name in ACTIVE:
        sy=h.SY[name];info=INFO[name];cases=phases=0
        m=h.machine(name)
        for c in SQ:
            b=0x22 if c!=0x22 else 0x33
            for maximum in (0,7,19,27,43,59,67):
                for victim in (0,5,17,25,41,57,65):
                    frame=([0x7f7f,256*b+c] if info['marker_HL'] else [256*b+(c|128)])
                    frame.extend([0x3456,256*19+victim,0x82a1])
                    m.sp=0x7ed0
                    m.memory[m.sp:m.sp+2*len(frame)]=b''.join(x.to_bytes(2,'little') for x in frame)
                    m.pc=sy['evasta'];m.hl=0x7f7f;m.de=0xf000+maximum;m.f=255
                    m.memory[0x7f00+b]=0;m.memory[0x7f00+c]=19
                    h.run_to(m,sy['scored'])
                    assert m.a==126+info['score_offset']+victim-maximum+field(c),(name,c,maximum,victim,m.a)
                    assert m.bc==256*b+c and m.ix==0x3456
                    assert m.memory[0x7f00+b]==19 and m.memory[0x7f00+c]==victim
                    assert int.from_bytes(m.memory[m.sp:m.sp+2],'little')==0x82a1
                    cases+=1
        for d in (0x82,0xf0):
            for state in (0,255):
                for flags in range(256):
                    for ret in (0x2d2b,0x2b2d):
                        m.sp=0x7ee8;m.memory[m.sp:m.sp+2]=ret.to_bytes(2,'little')
                        m.pc=sy['evasta'];m.hl=0x7f22;m.a=0x5a;m.d=d;m.e=0x43;m.f=flags
                        m.memory[0x7f7f]=state
                        h.run_to(m,sy['evaexi']+4)
                        expected=255 if d==0xf0 else 0
                        assert m.a==expected and m.memory[0x7f7f]==expected and bool(m.f&64)==(expected==0)
                        assert m.e==0x43 and m.sp==0x7ee8 and m.bc==ret
                        phases+=1
        reports.append(dict(name=name,valuation_cases=cases,phase_flag_cases=phases,all_destinations_and_piece_values=True,
                            exact_parent_frames=True,original_coordinate_restored=True))
        print('Valoracion y fronteras',name,':',cases,'casos; fases/flags:',phases,'correctos.',flush=True)
    (ROOT/'build/scalar-results.json').write_text(json.dumps(reports,indent=2)+'\n')


def decisions(limit=None):
    reports=[]
    for split in ('development','holdout'):
        records=json.loads((ROOT/'datasets'/f'{split}.json').read_text())
        if limit:records=records[:limit]
        for name in ACTIVE:
            stats=dict(positions=0,root_candidates=0,reply_candidates=0,child_lists=0,checked_scores=0,changed_choices=0,
                       candidate_order_preserved=True,tie_choices_preserved=True,board_stack_IY_code_preserved=True,
                       root_score_offset=INFO[name]['score_offset'])
            for i,item in enumerate(records):
                board=item['board'];best,rows=score(board,name);old,oldrows=score(board,'reference')
                assert [r[0] for r in rows]==[r[0] for r in oldrows]
                assert all(value-dict(oldrows)[move]==INFO[name]['score_offset'] for move,value in rows)
                assert (best[0] if best else None)==(old[0] if old else None)
                actual=traced_search(board,name,rows)
                assert actual['move']==(best[0] if best else None) and actual['score']==(best[1] if best else 0),(name,split,i,actual,best)
                stats['positions']+=1;stats['root_candidates']+=actual['root_words'];stats['reply_candidates']+=actual['reply_words']
                stats['child_lists']+=actual['child_lists'];stats['checked_scores']+=actual['scores']
                stats['changed_choices']+=actual['move']!=(old[0] if old else None)
                if (i+1)%100==0:print('Busqueda',name,split,i+1,'/',len(records),flush=True)
            reports.append(dict(name=name,split=split,**stats))
            (ROOT/'build/decision-results.json').write_text(json.dumps(reports,indent=2)+'\n')
            print('Resultado',name,split,stats,flush=True)


def keyboard():
    reports=[]
    for name in ACTIVE:
        sy=h.SY[name];m=h.machine(name);pairs=0
        for b in SQ:
            for c in SQ:
                m.set_memory_block(0xf001,notation((b,c)).encode());m.bc=0;m.hl=0x7f7f;m.de=0xf004;m.pc=sy['tramov']
                h.run_to(m,sy['aftmov']);assert m.bc==256*b+c and m.hl==0x7f00;pairs+=1
        for b in SQ:
            q=h.machine(name,True);assert h.enter(q,name,notation((b,0x77-b)))==256*b+0x77-b
        new=h.machine(name,True);old=h.machine('reference',True)
        h.enter(new,name,'e2e4');h.enter(old,'reference','e2e4')
        assert bytes(new.memory[0x4000:0x5b00])==bytes(old.memory[0x4000:0x5b00])
        reports.append(dict(name=name,coordinate_pairs=pairs,loaded_pairs=64,echo_identical=True))
        print('Teclado y eco',name,'correctos.',flush=True)
    (ROOT/'build/keyboard-results.json').write_text(json.dumps(reports,indent=2)+'\n')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stages',nargs='+',choices=['scalar','decisions','keyboard','playback'],default=['scalar','decisions','keyboard','playback'])
    parser.add_argument('--limit',type=int)
    args=parser.parse_args();setup()
    for stage in args.stages:
        if stage=='decisions':decisions(args.limit)
        else:{'scalar':scalar,'keyboard':keyboard,'playback':h.round_tests}[stage]()
