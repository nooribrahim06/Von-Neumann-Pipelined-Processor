# all numbers in hex format
# we always start by reset signal
# Interrupt test: INT 0, INT 1, INT 0 nested inside INT 1, INT inside a
# subroutine, flags saved by INT and restored by RTI, and ONE hardware
# interrupt (INTR.IN pulse) that arrives while the loop at 240 is running
# (run_course.py and course.do pulse it at cycle 110 after reset).
# Flags are written as C N Z. A taken JZ/JN/JC clears the flag it tested.
# R7 is only used by the hardware-interrupt handler.

.ORG 0  #reset address
200

.ORG 1  #hardware interrupt (INTR.IN) handler
700

.ORG 2  #INT 0 handler
500

.ORG 3  #INT 1 handler
600

# ---- INT 0: changes the flags, RTI must put them back
.ORG 500
OUT R1        #OUT=11
INC R4        #R4 = R4 + 1
SETC          #C=1
RTI

# ---- INT 1: calls INT 0 from inside the handler (nested)
.ORG 600
CMP R0, R0    #CNZ=001
INT 0         #nested: OUT=11, R4 = R4 + 1
IADD R4,R4,10 #R4 = R4 + 10
RTI

# ---- hardware interrupt: counts in R7
.ORG 700
INC R7        #R7=1
OUT R7        #OUT=1 (appears wherever the pulse lands)
RTI

.ORG 200
LDM R1, 11    #R1=11
LDM R2, 5     #R2=5
CMP R2, R1    #5-11: CNZ=110
INT 0         #OUT=11, R4=1; flags in handler 100, after RTI back to 110
JN 220        #taken (N restored to 1), N=0 -> CNZ=100
LDM R6, BAD   #shouldn't be executed

.ORG 220
JC 230        #taken (C restored to 1, SETC in the handler did not leak), CNZ=000
LDM R6, BAD   #shouldn't be executed

.ORG 230
CALL 300      #subroutine that does INT 1
OUT R4        #OUT=12 (1 + nested INT 0 + 10)
LDM R5, 8     #loop counter
LDM R3, 0
JMP 240

# ---- subroutine: INT inside a CALL
.ORG 300
INT 1         #OUT=11, R4=12; flags after RTI = flags before INT 1
RET

# ---- loop: the hardware interrupt arrives here
.ORG 240
IADD R3,R3,2    #R3 = R3 + 2
IADD R5,R5,FFFF #R5 = R5 - 1, Z=1 when it reaches 0
JZ 260          #taken on the 8th pass
JMP 240

.ORG 260
OUT R3        #OUT=10 (8 passes x 2)
OUT R5        #OUT=0

# expected: OUT = 11, 11, 12, 1 (hardware interrupt, during the loop), 10, 0
# final flags CNZ=100 (last IADD sets C, JZ clears Z)
# final: R1=11 R2=5 R3=10 R4=12 R5=0 R6=0 R7=1, SP=FFF
