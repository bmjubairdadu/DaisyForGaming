#ifndef _LINUX_CPU_BOOST_H
#define _LINUX_CPU_BOOST_H

#ifdef CONFIG_CPU_BOOST
void cpu_boost_kick_max(unsigned int duration_ms);
#else
static inline void cpu_boost_kick_max(unsigned int duration_ms)
{
}
#endif

#endif
