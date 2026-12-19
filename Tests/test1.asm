.ORG 0  #this is the reset address
200

.ORG 1  #this is the address of the hardware interrupt (INTR.IN) handler
0C00

.ORG 2  #this is the address of INT0
800

.ORG 3  #this is the address of INT1
0A00

# INT0
.ORG 800
ADD R0,R0,R0    #R0 = 0, Z=1
OUT R6          #OUT.PORT = AAAA
RTI

# INT1
.ORG 0A00
NOP
OUT R1          #OUT.PORT = 90
RTI

# Hardware interrupt, not raised in this test
.ORG 0C00
OUT R7
RTI

.ORG 200
IN R1     #R1=20 00000000000000000000000000100000
IN R2     #R2=70 00000000000000000000000001110000
IN R3     #R3=150 00000000000000000000000101010000
IN R4     #R4=2A0 00000000000000000000001010100000
IN R6     #R6=AAAA 00000000000000001010101010101010
IN R7     #R7=BBBB  00000000000000001011101110111011
PUSH R4   #SP=FFE, M[FFF]=2A0
JMP 30
INC R7	  # this statement shouldn't be executed,
 
#check flag fowarding
 
.ORG 30
AND R5,R1,R5   #R5=0 , Z = 1
INT 0
JZ  50      #Jump taken, Z = 0
INC R7      #this statement shouldn't be executed

#check on flag updated on jump
.ORG 50
JZ 100      #Jump Not taken

#check destination forwarding
NOT R5     #R5=FFFFFFFF, Z = 0,
INC R5     #R5=0, Z=1, C=1
IN  R6     #R6=600, flag no change
JZ  400     #jump taken, Z = 0
INC R1     #shouldn't be executed

#check on load use
.ORG 400
POP R6     #R6=2A0, SP=FFF
CALL 300    #SP=FFE, M[FFF] = return address
INT 1
INC R6	  #R6=3F1, executed only after CALL and INT 1 return, C--> 0, N-->0,Z-->0
NOP
NOP
HLT

.ORG 300
ADD R6,R3,R6 #R6=3F0
ADD R1,R1,R2 #R1=90, C->0,N=0, Z=0
RET
INC R7           #this shouldnot be executed

.ORG 500
NOP
NOP