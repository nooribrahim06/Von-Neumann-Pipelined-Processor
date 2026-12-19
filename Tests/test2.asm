.ORG 0
200

.ORG 200
LDM R2,7  #R2=7
LDM R0,0  #R0=0
LDM R1,40 #R1=40
LDM R3,30 #R3=30
LDM R4,5  #R4=5
JMP 20    #Jump to 20

.ORG 20
SUB R7, R2, R0  #R2 - R0
JZ 50 #jump to 50 if R0=R2 (not taken 7 times, then taken)
ADD R4,R4,R4 #R4 = R4*2
OUT R4    #A, 14, 28, 50, A0, 140, 280
INC R0
JMP 20 #jump to 20


.ORG 50
LDM R0,0 #R0=0
LDM R2,4 #R2=4
LDM R3,70 #R3=70
LDM R4,7  #R4=7
JMP 60 #jump to 60

.ORG 60
ADD R4,R4,R4 #R4 = R4*2
OUT R4  #E, 1C, 38, 70
INC R0
AND R5,R2,R0 #when R0 < R2(4) answer will be zero
JZ 60 #jump if R0 < R2 to 60 (taken 3 times, then not taken)
INC R4
OUT R4  #71
HLT