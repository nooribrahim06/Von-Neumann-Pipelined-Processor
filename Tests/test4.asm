.ORG 0  #reset address
200

.ORG 1  #hardware interrupt address
600

.ORG 2  #INT 0 address
500

#data
.ORG 700
1F
30
0

.ORG 200
#case 1: same register written 4 times, the newest value is used
LDM R1,0D
INC R1
INC R1
INC R1
OUT R1          #10

#case 2: load then use in the next instruction
LDM R2,700
LDD R3,0(R2)    #R3=1F
INC R3
OUT R3          #20

#case 3: loaded value stored by the next instruction
#the NOPs keep it separate from case 2
LDM R2,701
LDD R3,0(R2)    #R3=30
STD R3,1(R2)    #M[702]=30
LDD R4,1(R2)
NOP
NOP
NOP
OUT R4          #30

#case 4: JN taken, the next instruction is flushed
LDM R1,5
LDM R2,7
LDM R4,40
CMP R1,R2       #N=1
JN 260          #taken
INC R4          #shouldn't be executed
JMP 260

.ORG 260
OUT R4          #40

#case 5: JC taken and clears C, so the second JC is not taken
LDM R4,50
SETC
JC 280          #taken, C=0
INC R4          #shouldn't be executed
JMP 280

.ORG 280
JC 290          #not taken
JMP 2A0

.ORG 290
INC R4          #shouldn't be executed
JMP 2A0

.ORG 2A0
OUT R4          #50
JMP 2B0

#case 6: CALL inside CALL
.ORG 2B0
LDM R4,5C
CALL 400
INC R4
OUT R4          #60
JMP 2C0

#case 7: INT 0 changes the flags, RTI must restore them
.ORG 2C0
LDM R4,70
LDM R1,5
LDM R2,7
CMP R1,R1       #Z=1
INT 0
JZ 2D0          #taken
INC R4          #shouldn't be executed
JMP 2D0

.ORG 2D0
OUT R4          #70
JMP 2E0

#raise INTR.IN for one clock, 3 times: 20, 51 and 83 clocks after case 7 prints its number
#case 8: the handler prints 80, then 81, then 82 (all three are one case)
#case 9: the loop still runs exactly 20 times (hex), count it only if case 8 is correct
.ORG 2E0
LDM R7,80
LDM R6,70
LDM R1,20
LDM R2,1
JMP 2F0

.ORG 2F0
INC R6
SUB R1,R1,R2
JZ 300
JMP 2F0

.ORG 300
OUT R6          #90
HLT

#functions of case 6
.ORG 400
INC R4
CALL 420
INC R4
RET

.ORG 420
INC R4
RET

#INT 0 handler: changes the flags to Z=0, N=1
.ORG 500
CMP R1,R2
RTI

#hardware interrupt handler: prints R7, adds 1 to it, then sets Z=1, N=0
.ORG 600
OUT R7          #80, 81, 82
INC R7
CMP R7,R7
RTI

