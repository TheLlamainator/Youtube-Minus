#ifndef YouTubeMinus_Bridging_Header_h
#define YouTubeMinus_Bridging_Header_h

#include <Python/Python.h>

/// Initialize Python with proper PyConfig — done in ObjC to avoid Swift exclusive access issues
int PythonHelper_Initialize(const char *pythonHome, const char *libPath, const char *dynloadPath, const char *packagesPath);

#endif
