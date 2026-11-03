/* SPDX-License-Identifier: GPL-2.0-only */
/* Explicit laboratory binary; production policy tools never enable bypass.
 * Unload every window/DAX mapping driver and flush WB aliases before switching.
 * Build: cc -O2 -Wall -Wextra -Werror -o capcxl-dax-lab-ctl capcxl_dax_lab_ctl.c
 */
#define main capcxl_production_policy_main
#include "capcxl_memory_ctl.c"
#undef main

static void absent_module(const char *name)
{
        char path[160];
        snprintf(path,sizeof(path),"/sys/module/%s",name);
        require(access(path,F_OK) != 0, "unload all mapping drivers before switching mode");
}

int main(int argc, char **argv)
{
        bool on = argc == 4 && !strcmp(argv[2],"on");
        bool inspect = argc == 4 && !strcmp(argv[2],"inspect");
        if (argc == 4 && !strcmp(argv[2],"off")) {
                fprintf(stderr,"Refusing runtime off: raw WB DAX to UC protection requires a cold boot\n");
                return 2;
        }
        if (!on && !inspect) {
                fprintf(stderr,"Usage: %s BDF on|inspect JOURNAL (lab image only; restore by cold boot)\n",argv[0]);
                return 2;
        }
        require(geteuid()==0, "root laboratory controller required");
        const char *bdf=argv[1];
        require(strlen(bdf)==12 && strspn(bdf,"0123456789abcdefABCDEF:.")==12 && bdf[11]=='0',
                "invalid PF0 BDF");
        require(pci_attr(bdf,"vendor")==0x8086 && pci_attr(bdf,"device")==0x0ddb &&
                pci_attr(bdf,"class")==0x050210 && pci_attr(bdf,"revision")==3,
                "native PCI identity required before MMIO");
        for (unsigned i=0;!inspect && i<6;i++) absent_module((const char *[]){
                "capcxl_pid_windows","capcxl_windows","capcxl_pid_windows_test",
                "capcxl_windows_test","device_dax","kmem"}[i]);
        const char *lock_s=getenv("CAPCXL_POLICY_LOCK_FD");
        require(lock_s!=NULL, "runner must hold the inherited exclusive policy lock");
        uint64_t lock_n=number(lock_s); require(lock_n<=INT32_MAX,"invalid lock fd");
        int lockfd=(int)lock_n;
        struct stat expected_lock,actual_lock;
        char path[180]; snprintf(path,sizeof(path),"/run/lock/capcxl-%s.lock",bdf);
        require(!stat(path,&expected_lock) && !fstat(lockfd,&actual_lock) &&
                expected_lock.st_dev==actual_lock.st_dev && expected_lock.st_ino==actual_lock.st_ino &&
                !flock(lockfd,LOCK_EX|LOCK_NB),"invalid policy lock");
        journal=fopen(argv[3],"ax"); if(!journal) die("new journal required");
        snprintf(path,sizeof(path),"/sys/bus/pci/devices/%s/resource0",bdf);
        int fd=open(path,O_RDWR|O_SYNC); if(fd<0) die("BAR0");
        bar=mmap(NULL,CSR_LENGTH,PROT_READ|PROT_WRITE,MAP_SHARED,fd,CSR_BASE);
        if(bar==MAP_FAILED) die("BAR mapping");
        exact(ID,MAGIC_V4);
        // Bit 8 identifies the new full-bypass experiment. Bit 5's older
        // context-only ablation is not accepted as this baseline.
        exact(ID+8,UINT64_C(0x1df));
        if(inspect) {
                /* Read-only mode/counter attestation outside timed work.
                 * Do not pause a live mapping driver from this process. */
                uint64_t status=rd(POLICY),cap=rd(POLICY+56),hpa=rd(POLICY+16);
                require((status&28)==24 && (cap==0x16 || cap==0x96),"unexpected lab policy");
                require(!(rd(0x908)&UINT64_C(0x7fff9)),"live or faulted windows");
                exact(POLICY+24,UINT64_C(34359738368));
                exact(POLICY+32,hpa);exact(POLICY+40,hpa+UINT64_C(34359738368));
                exact(POLICY+48,UINT64_C(0x200000002));
                exact(POLICY+64,UINT64_C(0x20261011000103de));
                exact(OBJECT+8,6);exact(OBJECT+0x18,UINT64_C(33317453824));
                const uint64_t meta=(UINT64_C(1)<<48)|(UINT64_C(3)<<29)|(UINT64_C(1)<<28);
                for(unsigned i=0;i<SAT_COUNT;i++)exact(SAT+32*i,cap==0x16 && i==SAT_COUNT-1?meta:0);
                uint64_t counts[12];for(unsigned i=0;i<12;i++)counts[i]=rd(OBJECT+0x80+8*i);
                require(rd(POLICY)==status && rd(POLICY+56)==cap,"policy changed during inspection");
                printf("{\"laboratory_only\":true,\"raw_dax\":%s,\"paused\":%s,"
                       "\"hpa\":%" PRIu64 ",\"hdm_bytes\":34359738368,\"payload_bytes\":33317453824,"
                       "\"object_counters\":[",cap==0x96?"true":"false",status&1?"true":"false",hpa);
                for(unsigned i=0;i<12;i++)printf("%s%" PRIu64,i?",":"",counts[i]);
                printf("],\"hardware_measurement\":false}\n");
                goto done;
        }
        // Reject repeat activation BEFORE any pause: a previous raw WB arm
        // may still have cached lines even if its driver has been unloaded.
        exact(POLICY+56,0x16);
        pause_and_drain();
        exact(OBJECT+8,6); // both directories healthy, initialized and idle
        require((rd(0x908)&UINT64_C(0x7ffff))==6,
                "mapping windows must all be revoked, quiesced and idle");
        require((rd(POLICY)&31)==27,"HDM and both DDR channels must be ready");
        exact(POLICY+64,UINT64_C(0x20261011000103de));
        uint64_t hpa=rd(POLICY+16),size=rd(POLICY+24);
        require(hpa && hpa<(UINT64_C(1)<<52) && size==UINT64_C(34359738368) &&
                size<=(UINT64_C(1)<<52)-hpa && !(hpa&((UINT64_C(1)<<28)-1)),
                "unexpected HDM geometry");
        exact(POLICY+32,hpa);exact(POLICY+40,hpa+size);
        exact(POLICY+48,UINT64_C(0x200000002));
        exact(POLICY+56,0x16);
        const uint64_t meta=(UINT64_C(1)<<48)|(UINT64_C(3)<<29)|(UINT64_C(1)<<28);
        for(unsigned i=0;i<SAT_COUNT;i++) exact(SAT+32*i,i==SAT_COUNT-1 ? meta : 0);
        for(unsigned i=0;i<SAT_COUNT;i++) wr(SAT+32*i,0);
        for(unsigned i=0;i<SAT_COUNT;i++) exact(SAT+32*i,0);
        wr(POLICY+56,0x96);exact(POLICY+56,0x96);
        wr(POLICY,0);
        require((rd(POLICY)&29)==24,"raw DAX admission did not resume");
        printf("{\"laboratory_only\":true,\"raw_dax\":true,\"paused\":false,"
               "\"hpa\":%" PRIu64 ",\"hdm_bytes\":%" PRIu64 ",\"hardware_measurement\":false}\n",
               hpa,size);
done:
        if(fflush(journal)||fsync(fileno(journal))) die("journal sync");
        munmap((void *)bar,CSR_LENGTH);close(fd);fclose(journal);
        return 0;
}
