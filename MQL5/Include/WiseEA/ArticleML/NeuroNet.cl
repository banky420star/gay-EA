// ArticleML/NeuroNet.cl — INTERFACE STUB.
// Replace with the article's NeuroNet.cl from https://www.mql5.com/en/articles/17939
// Expected kernels (commented — uncomment and implement when article package arrives):
// __kernel void matmul_forward(__global const float* A, __global const float* B, __global float* C, int M, int N, int K) { ... }
// __kernel void lstm_cell_forward(...) { ... }
// __kernel void matmul_backward(...) { ... }
// __kernel void activation_backward(...) { ... }

// Trivial no-op kernel so the file is a valid OpenCL program:
__kernel void wiseea_noop(__global float* dummy)
{
   int i = get_global_id(0);
   if (i < 0) dummy[i] = 0.0f; // never executes; placeholder
}