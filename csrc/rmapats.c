// file = 0; split type = patterns; threshold = 100000; total count = 0.
#include <stdio.h>
#include <stdlib.h>
#include <strings.h>
#include "rmapats.h"

void  schedNewEvent (struct dummyq_struct * I1462, EBLK  * I1457, U  I622);
void  schedNewEvent (struct dummyq_struct * I1462, EBLK  * I1457, U  I622)
{
    U  I1747;
    U  I1748;
    U  I1749;
    struct futq * I1750;
    struct dummyq_struct * pQ = I1462;
    I1747 = ((U )vcs_clocks) + I622;
    I1749 = I1747 & ((1 << fHashTableSize) - 1);
    I1457->I668 = (EBLK  *)(-1);
    I1457->I669 = I1747;
    if (0 && rmaProfEvtProp) {
        vcs_simpSetEBlkEvtID(I1457);
    }
    if (I1747 < (U )vcs_clocks) {
        I1748 = ((U  *)&vcs_clocks)[1];
        sched_millenium(pQ, I1457, I1748 + 1, I1747);
    }
    else if ((peblkFutQ1Head != ((void *)0)) && (I622 == 1)) {
        I1457->I671 = (struct eblk *)peblkFutQ1Tail;
        peblkFutQ1Tail->I668 = I1457;
        peblkFutQ1Tail = I1457;
    }
    else if ((I1750 = pQ->I1363[I1749].I691)) {
        I1457->I671 = (struct eblk *)I1750->I689;
        I1750->I689->I668 = (RP )I1457;
        I1750->I689 = (RmaEblk  *)I1457;
    }
    else {
        sched_hsopt(pQ, I1457, I1747);
    }
}
void  rmaPropagate89_simv_daidir (UB  * pcode, scalar  val)
{
    UB  * I1815;
    *(pcode + 0) = val;
    pcode += 8;
    UB  * I746 = *(UB  **)(pcode + 0);
    if (I746 != (UB  *)(pcode + 0)) {
        RmaSwitchGate  * I1843 = (RmaSwitchGate  *)I746;
        RmaSwitchGate  * I993 = 0;
        do {
            RmaIbfPcode  * I1116 = (RmaIbfPcode  *)(((UB  *)I1843) + 24U);
            ((FP )(I1116->I1116))((void *)I1116->pcode, val);
            RmaDoublyLinkedListElem  I1844;
            I1844.I993 = 0;
            RmaSwitchGateInCbkListInfo  I1845;
            I1845.I1307 = 0;
            I993 = (RmaSwitchGate  *)I1843->I637.I1846.I993;
        } while ((UB  *)(I1843 = I993) != (UB  *)I746);
    }
}
#ifdef __cplusplus
extern "C" {
#endif
void SinitHsimPats(void);
#ifdef __cplusplus
}
#endif
