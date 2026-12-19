.ORG 0  #reset address
200

#data
.ORG 700
2F
40
703
50

.ORG 200

LDM R1,10
LDM R2,0
SWAP R2,R1
MOV R3,R2
OUT R3          #10


LDM R1,0
LDM R2,20
SWAP R2,R1
MOV R3,R1
OUT R3          #20


LDM R2,700
LDD R3,0(R2)    #R3=2F
NOP
INC R3
OUT R3          #30

#the NOPs in cases 4 and 5 keep them separate from case 3


LDM R2,700
INC R2          #R2=701
LDD R3,0(R2)
NOP
NOP
NOP
OUT R3          #40


LDM R2,702
LDD R4,0(R2)    #R4=703
LDD R3,0(R4)
NOP
NOP
NOP
OUT R3          #50

HLT