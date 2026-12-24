// Bakes the crash basin's landform and its ground and rock surfaces.
// Everything is computed here from seeded noise and simple erosion: no
// photographs, scans or third-party assets. Run through bake.py, which packs
// the raw output into earned_eye/*.surf. Presentation only.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <random>
#include <string>
#include <vector>

struct V2 { double x, y; };
static double clamp01(double v) { return std::clamp(v, 0.0, 1.0); }
static double mix(double a, double b, double t) { return a + (b - a)*t; }
static double smooth(double a, double b, double v) { const double t = clamp01((v - a)/(b - a)); return t*t*(3 - 2*t); }
static std::uint32_t hash(std::uint32_t x, std::uint32_t y, std::uint32_t s) {
    std::uint32_t h = x*0x8da6b343u ^ y*0xd8163841u ^ s*0xcb1ab31fu;
    h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 12; h *= 0x297a2d39u; h ^= h >> 15;
    return h;
}
static double rnd(std::uint32_t x, std::uint32_t y, std::uint32_t s) { return hash(x, y, s)/4294967296.0; }

// Gradient noise, periodic with integer period `per` (0: not periodic). About -1..1.
static double perlin(double x, double y, int per, std::uint32_t seed) {
    const double fx = std::floor(x), fy = std::floor(y);
    const int ix = static_cast<int>(fx), iy = static_cast<int>(fy);
    const double u = x - fx, v = y - fy;
    auto g = [&](int cx, int cy, double dx, double dy) {
        if (per > 0) { cx = ((cx % per) + per) % per; cy = ((cy % per) + per) % per; }
        const double a = rnd(static_cast<std::uint32_t>(cx), static_cast<std::uint32_t>(cy), seed)*6.283185307;
        return std::cos(a)*dx + std::sin(a)*dy;
    };
    auto f = [](double t) { return t*t*t*(t*(t*6 - 15) + 10); };
    const double a = mix(g(ix, iy, u, v), g(ix + 1, iy, u - 1, v), f(u));
    const double b = mix(g(ix, iy + 1, u, v - 1), g(ix + 1, iy + 1, u - 1, v - 1), f(u));
    return 1.5*mix(a, b, f(v));
}
static double fbm(double x, double y, int per, int oct, double gain, std::uint32_t seed) {
    double s = 0, a = 1, n = 0;
    for (int o = 0; o < oct; ++o) { s += a*perlin(x, y, per, seed + o); n += a; a *= gain; x *= 2; y *= 2; per *= 2; }
    return s/n;
}
static double ridged(double x, double y, int oct, std::uint32_t seed) {
    double s = 0, a = 1, n = 0, w = 1;
    for (int o = 0; o < oct; ++o) {
        double r = 1 - std::abs(perlin(x, y, 0, seed + o)); r *= r;
        s += a*r*w; n += a; w = clamp01(r*1.6); a *= 0.5; x *= 2.03; y *= 2.03;
    }
    return s/n;
}

static void save(const std::string& path, const std::vector<std::uint8_t>& d) {
    std::FILE* f = std::fopen(path.c_str(), "wb"); std::fwrite(d.data(), 1, d.size(), f); std::fclose(f);
}

// ---------------------------------------------------------------- landform
constexpr int N = 1536;
constexpr double CELL = 0.5, CX = 18, CZ = -6;   // metres; scene x, z of the map's centre
using Grid = std::vector<float>;

static double box_distance(double x, double z) {
    const double dx = std::max({-7.0 - x, x - 49.0, 0.0}), dz = std::max({-31.0 - z, z - 19.0, 0.0});
    return std::hypot(dx, dz);
}

static double landform(double x, double z) {
    const double wx = x + 26*fbm(x/90, z/90, 0, 3, 0.5, 11), wz = z + 26*fbm(x/90, z/90, 0, 3, 0.5, 19);
    const double r = std::hypot(wx - CX, wz - CZ), angle = std::atan2(wz - CZ, wx - CX);
    // The rim is not a bowl: it stands high in places and opens to a plain in others.
    const double rim = clamp01(0.62 + 0.55*std::sin(angle*2 + 0.7) + 0.40*std::sin(angle*3 - 1.1) + 0.35*fbm(wx/150, wz/150, 0, 2, 0.5, 31));
    const double rise = smooth(78 + 26*(1 - rim), 205 + 60*(1 - rim), r);
    double m = ridged(wx/125, wz/125, 7, 41);
    m = rise*(14 + 66*rim)*(0.22 + 0.95*m);
    // Hard beds hold cliffs and flat tops.
    const double step = 13, level = m/step + 0.35*fbm(wx/60, wz/60, 0, 2, 0.5, 53);
    const double terrace = (std::floor(level) + smooth(0.30, 0.92, level - std::floor(level)))*step;
    m = mix(m, terrace, 0.62*rise*smooth(-0.25, 0.35, fbm(wx/140, wz/140, 0, 2, 0.5, 61)));
    // A second, higher range far behind the openings.
    m += smooth(255, 350, r)*(48 + 50*(1 - rim))*(0.25 + 0.9*ridged(wx/170 + 9, wz/170, 6, 71));
    // Isolated buttes on the plain.
    static const double butte[][4] = {{-62, -58, 15, 17}, {104, 34, 19, 22}, {74, -92, 11, 12}, {-48, 66, 13, 11}};
    for (const auto& b : butte) {
        // Broken outline, stepped cliffs, one shoulder lower than the other, long scree.
        const double d = std::hypot((wx - b[0])*0.8, (wz - b[1])*1.2)*(1 + 0.75*fbm(x/17, z/17, 0, 4, 0.55, 83)) + 3.5*std::abs(perlin(x/4.2, z/4.2, 0, 85))*0.8;
        const double cap = b[3]*(0.80 + 0.45*fbm(x/14, z/14, 0, 3, 0.5, 89));
        double up = cap*(0.52*(1 - smooth(b[2]*0.50, b[2]*0.58, d)) + 0.48*(1 - smooth(b[2]*0.78, b[2]*0.90, d)));
        m = std::max(m, up + b[3]*0.34*std::pow(1 - smooth(b[2]*0.7, b[2]*2.4, d), 1.5));
    }
    const double plain = 1.5*fbm(x/46, z/46, 0, 4, 0.5, 97) + 0.16*fbm(x/5, z/5, 0, 3, 0.5, 101);
    // Wind-built dunes, steep to the lee, in two fields.
    const double field = smooth(0.05, 0.45, fbm(x/80 + 3, z/80, 0, 2, 0.5, 103))*(1 - smooth(4, 14, m));
    const double phase = (x*0.86 + z*0.5)/7.5 + 1.1*fbm(x/22, z/22, 0, 3, 0.5, 107);
    const double p = phase - std::floor(phase);
    const double dune = 0.95*field*(p < 0.72 ? std::pow(p/0.72, 1.6) : 1 - smooth(0.72, 1.0, p));
    return m + plain + dune;
}

static void craters(Grid& h) {
    std::mt19937 rng(0x45E7);
    std::uniform_real_distribution<double> u(0, 1);
    for (int i = 0; i < 260; ++i) {
        const double radius = std::min(17.0, 1.3*std::pow(1 - u(rng)*0.985, -0.62));
        const double x = CX + (u(rng) - 0.5)*430, z = CZ + (u(rng) - 0.5)*430, age = 0.25 + 0.75*u(rng);
        const int cx = static_cast<int>((x - CX)/CELL + N/2.0), cz = static_cast<int>((z - CZ)/CELL + N/2.0), reach = static_cast<int>(radius*2.4/CELL) + 1;
        for (int j = std::max(0, cz - reach); j <= std::min(N - 1, cz + reach); ++j)
            for (int k = std::max(0, cx - reach); k <= std::min(N - 1, cx + reach); ++k) {
                const double px = (k - N/2.0)*CELL + CX, pz = (j - N/2.0)*CELL + CZ;
                const double d = std::hypot(px - x, pz - z)/radius*(1 + 0.12*fbm(px/radius, pz/radius, 0, 2, 0.5, 200 + i));
                if (d > 2.3) continue;
                const double bowl = d < 1 ? -0.30*(1 - d*d) : 0, lip = 0.085*std::exp(-std::pow((d - 1.02)/0.20, 2)) + 0.03*std::exp(-std::pow((d - 1.2)/0.5, 2));
                h[j*N + k] += static_cast<float>(radius*age*(bowl + lip));
            }
    }
}

// Rain-less basin, old water and gravity: droplets carve and lay down sediment.
static void erode(Grid& h, Grid& flow, Grid& laid, int drops) {
    std::mt19937 rng(77);
    std::uniform_real_distribution<float> u(9, N - 10);
    for (int d = 0; d < drops; ++d) {
        float x = u(rng), y = u(rng), dx = 0, dy = 0, speed = 1, water = 1, load = 0;
        for (int s = 0; s < 90; ++s) {
            const int ix = static_cast<int>(x), iy = static_cast<int>(y);
            const float fx = x - ix, fy = y - iy;
            float* c = &h[iy*N + ix];
            const float gx = (c[1] - c[0])*(1 - fy) + (c[N + 1] - c[N])*fy, gy = (c[N] - c[0])*(1 - fx) + (c[N + 1] - c[1])*fx;
            const float before = c[0]*(1 - fx)*(1 - fy) + c[1]*fx*(1 - fy) + c[N]*(1 - fx)*fy + c[N + 1]*fx*fy;
            dx = dx*0.08f - gx*0.92f; dy = dy*0.08f - gy*0.92f;
            const float len = std::hypot(dx, dy);
            if (len < 1e-5f) break;
            dx /= len; dy /= len;
            const float nx = x + dx, ny = y + dy;
            if (nx < 9 || ny < 9 || nx > N - 10 || ny > N - 10) break;   // no bottomless drain at the map's edge
            const int jx = static_cast<int>(nx), jy = static_cast<int>(ny);
            const float ax = nx - jx, ay = ny - jy; const float* e = &h[jy*N + jx];
            const float after = e[0]*(1 - ax)*(1 - ay) + e[1]*ax*(1 - ay) + e[N]*(1 - ax)*ay + e[N + 1]*ax*ay, fall = after - before;
            const float capacity = std::max(-fall, 0.01f)*speed*water*5.0f;
            const float w[4] = {(1 - fx)*(1 - fy), fx*(1 - fy), (1 - fx)*fy, fx*fy}; const int at[4] = {0, 1, N, N + 1};
            flow[iy*N + ix] += water;
            if (load > capacity || fall > 0) {
                const float drop = fall > 0 ? std::min(fall, load) : (load - capacity)*0.25f;
                load -= drop;
                for (int i = 0; i < 4; ++i) { c[at[i]] += drop*w[i]; laid[iy*N + ix + at[i]] += drop*w[i]; }
            } else {
                const float cut = std::min({(capacity - load)*0.22f, -fall*0.5f, 0.05f});   // capped, or pits feed themselves
                load += cut;
                // Spread the cut so channels are valleys, not needle scratches.
                for (int j = -2; j <= 2; ++j) for (int i = -2; i <= 2; ++i) {
                    const float k = std::max(0.0f, 2.6f - std::hypot(static_cast<float>(i), static_cast<float>(j)))/21.5f;
                    const int q = std::clamp(iy + j, 0, N - 1)*N + std::clamp(ix + i, 0, N - 1);
                    h[q] -= cut*k;
                }
            }
            speed = std::sqrt(std::max(0.05f, speed*speed - fall*0.6f));
            water *= 0.985f; x = nx; y = ny;
        }
    }
}
// Loose debris slides until it rests near 36 degrees; hard beds hold steeper.
static void slump(Grid& h, Grid& laid, int passes) {
    const float rest = static_cast<float>(CELL*0.80);
    for (int p = 0; p < passes; ++p)
        for (int y = 1; y < N - 1; ++y) for (int x = 1; x < N - 1; ++x) {
            const int i = y*N + x; int best = -1; float worst = rest*(1.0f + 1.6f*static_cast<float>(rnd(x/5, y/5, 5) > 0.62));
            for (int q : {i - 1, i + 1, i - N, i + N}) if (h[i] - h[q] > worst) { worst = h[i] - h[q]; best = q; }
            if (best >= 0) { const float m = (h[i] - h[best] - rest)*0.28f; h[i] -= m; h[best] += m; laid[best] += m*0.35f; }
        }
}

static void bake_landform(const std::string& out) {
    Grid h(N*N), flow(N*N, 0), laid(N*N, 0);
    for (int y = 0; y < N; ++y) for (int x = 0; x < N; ++x) h[y*N + x] = static_cast<float>(landform((x - N/2.0)*CELL + CX, (y - N/2.0)*CELL + CZ));
    craters(h);
    for (int round = 0; round < 3; ++round) { erode(h, flow, laid, 700000); slump(h, laid, 14); }
    float lo = 1e9f, hi = -1e9f;
    double mean = 0; int count = 0;
    for (int y = 0; y < N; ++y) for (int x = 0; x < N; ++x) {
        const double px = (x - N/2.0)*CELL + CX, pz = (y - N/2.0)*CELL + CZ;
        if (box_distance(px, pz) <= 0) { mean += h[y*N + x]; ++count; }
    }
    mean /= count;
    for (int y = 0; y < N; ++y) for (int x = 0; x < N; ++x) {
        const double d = box_distance((x - N/2.0)*CELL + CX, (y - N/2.0)*CELL + CZ);
        // Where the wreck can go the land lies almost flat, then finds its own shape.
        float& v = h[y*N + x]; v = static_cast<float>((v - mean)*mix(0.16, 1.0, smooth(0, 38, d)));
        lo = std::min(lo, v); hi = std::max(hi, v);
    }
    std::vector<std::uint8_t> bytes(N*N*2), mask(N*N*3);
    for (int i = 0; i < N*N; ++i) {
        const auto q = static_cast<std::uint16_t>(std::lround((h[i] - lo)/(hi - lo)*65535));
        bytes[i*2] = q & 255; bytes[i*2 + 1] = q >> 8;
    }
    // Sky openness: how much of the sky each point sees, from 12 horizons.
    for (int y = 0; y < N; ++y) for (int x = 0; x < N; ++x) {
        double open = 0;
        for (int a = 0; a < 12; ++a) {
            const double c = std::cos(a*0.5236), s = std::sin(a*0.5236); double top = 0;
            for (double d = 1.5; d < 90; d *= 1.55) {
                const int qx = static_cast<int>(x + c*d), qy = static_cast<int>(y + s*d);
                if (qx < 0 || qy < 0 || qx >= N || qy >= N) break;
                top = std::max(top, (h[qy*N + qx] - h[y*N + x])/(d*CELL));
            }
            open += 1 - top/std::sqrt(1 + top*top);
        }
        const int i = y*N + x;
        mask[i*3] = static_cast<std::uint8_t>(255*clamp01(std::log1p(flow[i])/5.5));
        mask[i*3 + 1] = static_cast<std::uint8_t>(255*clamp01(laid[i]*0.55));
        mask[i*3 + 2] = static_cast<std::uint8_t>(255*clamp01(open/12));
    }
    save(out + "/land.u16", bytes); save(out + "/land_mask.rgb", mask);
    std::printf("land %d %.3f %.1f %.1f %.5f %.5f\n", N, CELL, CX, CZ, lo, hi);
}

// ---------------------------------------------------------------- surfaces
// A seamless square: height (metres) and colour, written as colour+height and
// normal+roughness+occlusion.
struct Surface {
    int n; double metres; std::vector<double> h; std::vector<std::array<double, 3>> c; std::vector<double> rough;
    Surface(int size, double m) : n(size), metres(m), h(size*size, 0), c(size*size), rough(size*size, 0.95) {}
    double at(int x, int y) const { return h[((y + n) % n)*n + (x + n) % n]; }
};

static void write(const Surface& s, const std::string& path, double range) {
    const int n = s.n; std::vector<std::uint8_t> a(n*n*4), b(n*n*4);
    double lo = 1e9, hi = -1e9; for (double v : s.h) { lo = std::min(lo, v); hi = std::max(hi, v); }
    const double texel = s.metres/n;
    for (int y = 0; y < n; ++y) for (int x = 0; x < n; ++x) {
        const int i = y*n + x;
        // Occlusion from the neighbourhood at three radii.
        double occ = 0;
        for (int r : {3, 9, 26}) {
            double higher = 0;
            for (int k = 0; k < 8; ++k) higher += std::max(0.0, s.at(x + static_cast<int>(std::lround(std::cos(k*0.7854)*r)), y + static_cast<int>(std::lround(std::sin(k*0.7854)*r))) - s.h[i])/(r*texel);
            occ += clamp01(higher/8*1.3)/3;
        }
        const double gx = (s.at(x + 1, y) - s.at(x - 1, y))/(2*texel), gy = (s.at(x, y + 1) - s.at(x, y - 1))/(2*texel), l = std::sqrt(1 + gx*gx + gy*gy);
        for (int k = 0; k < 3; ++k) a[i*4 + k] = static_cast<std::uint8_t>(255*clamp01(std::pow(clamp01(s.c[i][k]*(1 - 0.45*occ)), 1/2.2)));
        a[i*4 + 3] = static_cast<std::uint8_t>(1 + 254*clamp01((s.h[i] - lo)/(range > 0 ? range : hi - lo)));
        b[i*4] = static_cast<std::uint8_t>(127.5 - 127.4*gx/l); b[i*4 + 1] = static_cast<std::uint8_t>(127.5 - 127.4*gy/l);
        b[i*4 + 2] = static_cast<std::uint8_t>(255*clamp01(s.rough[i])); b[i*4 + 3] = static_cast<std::uint8_t>(1 + 254*clamp01(1 - occ));
    }
    save(path + "_colour.rgba", a); save(path + "_normal.rgba", b);
    std::printf("surface %s %d %.2f relief %.4f\n", path.c_str(), n, s.metres, hi - lo);
}

using C3 = std::array<double, 3>;
static C3 tone(const C3& a, double k) { return {a[0]*k, a[1]*k, a[2]*k}; }
static C3 blend(const C3& a, const C3& b, double t) { return {mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)}; }

// Broken stones pressed into dust: each is a clipped polyhedron, half buried.
static void stones(Surface& s, int count, double smallest, double largest, double power, double patchy, std::uint32_t seed) {
    std::mt19937 rng(seed); std::uniform_real_distribution<double> u(0, 1);
    static const C3 kinds[] = {{0.155, 0.128, 0.108}, {0.215, 0.168, 0.130}, {0.105, 0.098, 0.095}, {0.275, 0.215, 0.165}, {0.185, 0.120, 0.082}};
    const double texel = s.metres/s.n; const int n = s.n;
    std::vector<double> sizes(count);
    for (double& v : sizes) { const double q = u(rng); v = std::pow(std::pow(smallest, -power) + q*(std::pow(largest, -power) - std::pow(smallest, -power)), -1/power); }
    std::sort(sizes.begin(), sizes.end());
    for (double size : sizes) {
        double x = u(rng), y = u(rng);
        for (int t = 0; t < 6 && u(rng) < patchy*smooth(0.1, -0.35, fbm(x*3, y*3, 3, 3, 0.55, seed + 9)); ++t) { x = u(rng); y = u(rng); }
        const double turn = u(rng)*6.2832, squash = 0.62 + 0.38*u(rng), bury = 0.15 + 0.45*u(rng), tall = 0.55 + 0.35*u(rng);
        struct Plane { double a, b, c, d; }; std::array<Plane, 13> planes{};
        for (auto& p : planes) {
            const double t = u(rng)*6.2832, up = u(rng); const double w = std::sqrt(1 - up*up);
            p = {std::cos(t)*w, std::sin(t)*w, up, 0.72 + 0.28*u(rng)};
        }
        const C3 base = tone(kinds[static_cast<int>(u(rng)*5) % 5], 0.8 + 0.5*u(rng)); const double shade = u(rng);
        const int reach = static_cast<int>(size/texel) + 2, cx = static_cast<int>(x*n), cy = static_cast<int>(y*n);
        const double ground = s.h[(cy % n)*n + cx % n];
        for (int j = -reach; j <= reach; ++j) for (int i = -reach; i <= reach; ++i) {
            const double rx = (i*std::cos(turn) + j*std::sin(turn))*texel/size, ry = (-i*std::sin(turn) + j*std::cos(turn))*texel/size/squash;
            if (rx*rx + ry*ry > 1.1) continue;
            double top = 1e9;
            for (const auto& p : planes) {
                if (p.c > 0.05) top = std::min(top, (p.d - p.a*rx - p.b*ry)/p.c);
                else if (p.a*rx + p.b*ry > p.d) top = -1;
            }
            top = std::min(top, std::sqrt(std::max(0.0, 1.1 - rx*rx - ry*ry)));
            const int q = ((cy + j + n) % n)*n + (cx + i + n) % n;
            const double grit = size*0.05*fbm((cx + i)*0.22 + shade*50, (cy + j)*0.22, 0, 2, 0.5, seed + 3);
            const double z = ground + size*tall*(top - bury) + grit;
            const double rise = z - s.h[q];
            if (top <= 0 || rise <= 0) {
                // Dust drifts up against the stone.
                continue;
            }
            s.h[q] = z;
            const double dusted = smooth(0.30, 0.0, rise/(size*tall))*0.8 + 0.30*smooth(0.55, 0.95, top)*(0.5 + 0.5*shade);
            s.c[q] = blend(tone(base, 0.86 + 0.28*rnd(q, 3, seed)), s.c[q], clamp01(dusted));
            s.rough[q] = mix(0.78, 0.96, clamp01(dusted));
        }
    }
}

static const C3 DUST{0.262, 0.183, 0.122}, PALE{0.345, 0.255, 0.178}, DARK{0.165, 0.118, 0.084};
static void dust_bed(Surface& s, double relief, std::uint32_t seed) {
    for (int y = 0; y < s.n; ++y) for (int x = 0; x < s.n; ++x) {
        const double u = static_cast<double>(x)/s.n, v = static_cast<double>(y)/s.n; const int i = y*s.n + x;
        const double big = fbm(u*3, v*3, 3, 5, 0.52, seed), fine = fbm(u*48, v*48, 48, 4, 0.6, seed + 20), grain = rnd(x, y, seed);
        s.h[i] = relief*big + 0.0022*fine + 0.0010*grain;
        s.c[i] = tone(blend(blend(DARK, DUST, smooth(-0.75, 0.05, big)), PALE, 0.65*smooth(0.0, 0.7, big + 0.35*fine)), 0.90 + 0.20*grain);
        s.rough[i] = 0.97;
    }
}

static void bake_gravel(const std::string& out) {
    Surface s(2048, 3.2); dust_bed(s, 0.020, 301);
    stones(s, 52000, 0.0032, 0.080, 2.05, 0.75, 311);
    write(s, out + "/gravel", 0);
}
// Fine dust: wind ripples with rounded crests, a few half-sunk stones.
static void bake_sand(const std::string& out) {
    Surface s(1024, 3.0); dust_bed(s, 0.010, 401);
    for (int y = 0; y < s.n; ++y) for (int x = 0; x < s.n; ++x) {
        const double u = static_cast<double>(x)/s.n, v = static_cast<double>(y)/s.n; const int i = y*s.n + x;
        const double warp = 0.55*fbm(u*2, v*2, 2, 4, 0.5, 411) + 0.05*fbm(u*14, v*14, 14, 2, 0.5, 413);
        const double p = u*22 + v*5 + warp*3.0, f = p - std::floor(p);
        const double crest = f < 0.66 ? std::pow(f/0.66, 1.35) : 1 - smooth(0.66, 1.0, f);
        const double here = 0.35 + 0.65*smooth(-0.4, 0.3, fbm(u*3, v*3, 3, 3, 0.5, 419));
        s.h[i] += 0.012*crest*here;
        s.c[i] = tone(s.c[i], 0.90 + 0.17*crest*here);
    }
    stones(s, 1500, 0.004, 0.032, 2.0, 0.8, 431);
    write(s, out + "/sand", 0);
}

// Layered bedrock seen face on: beds of uneven hardness stand proud or lie cut
// back, joints split them into blocks, and every face is chipped at all sizes.
static double facets(double u, double v, int k, std::uint32_t seed, double& edge) {
    // Tilted planes over random cells: the angular look of broken stone.
    double a = 1e9, b = 1e9, plane = 0; const int cj = static_cast<int>(std::floor(v*k)), ci = static_cast<int>(std::floor(u*k));
    for (int j = cj - 1; j <= cj + 1; ++j) for (int i = ci - 1; i <= ci + 1; ++i) {
        const std::uint32_t wi = ((i % k) + k) % k, wj = ((j % k) + k) % k;
        const double dx = u*k - i - rnd(wi, wj, seed), dy = v*k - j - rnd(wi, wj, seed + 1), d = dx*dx + dy*dy;
        if (d < a) { b = a; a = d; plane = (rnd(wi, wj, seed + 2) - 0.5)*1.7*dx + (rnd(wi, wj, seed + 3) - 0.5)*1.7*dy + 0.22*(rnd(wi, wj, seed + 4) - 0.5); } else if (d < b) b = d;
    }
    edge = std::sqrt(b) - std::sqrt(a); return plane;
}
static void bake_rock(const std::string& out) {
    Surface s(2048, 4.0); const int n = s.n;
    // Beds of unequal thickness that still wrap round the tile.
    std::vector<double> top{0}; { std::mt19937 rng(505); std::uniform_real_distribution<double> u(0, 1); while (top.back() < 1) top.push_back(top.back() + 0.012 + 0.085*std::pow(u(rng), 2.4)); for (double& t : top) t /= top.back(); }
    const int beds = static_cast<int>(top.size()) - 1;
    for (int y = 0; y < n; ++y) for (int x = 0; x < n; ++x) {
        const double u = static_cast<double>(x)/n, v = static_cast<double>(y)/n; const int i = y*n + x;
        const double wv = v + 0.026*fbm(u*3, v*3, 3, 3, 0.5, 551) + 0.0085*fbm(u*13, v*13, 13, 6, 0.62, 561), wu = u + 0.024*fbm(u*9, v*9, 9, 6, 0.62, 571);
        const double show = smooth(-0.30, 0.30, fbm(u*5, v*5, 5, 4, 0.55, 573)), crack = smooth(-0.15, 0.35, fbm(u*7, v*7, 7, 4, 0.55, 577));
        const double t = wv - std::floor(wv);
        const int bed = std::clamp(static_cast<int>(std::upper_bound(top.begin(), top.end(), t) - top.begin()) - 1, 0, beds - 1);
        const double thick = top[bed + 1] - top[bed], f = (t - top[bed])/thick, hard = rnd(bed, 7, 507);
        // Upright joints: each bed breaks at its own spacing.
        const int splits = 3 + static_cast<int>(rnd(bed, 8, 507)*std::min(14.0, 0.45/thick)); const double q = wu*splits + rnd(bed, 9, 507) + 0.12*(f - 0.5);
        const int block = ((static_cast<int>(std::floor(q)) % splits) + splits) % splits; const double g = q - std::floor(q), wide = 1.0/splits;
        const double lift = rnd(bed, block, 509), lost = rnd(bed, block, 511) > 0.84 ? 1 : 0;
        const double to_joint = std::min(g, 1 - g)*wide, to_bed = std::min(f, 1 - f)*thick;
        double e1, e2, e3, e4;
        const double c1 = facets(wu, wv, 9, 521, e1), c2 = facets(wu + 0.01*c1, wv, 23, 531, e2), c3 = facets(wu, wv + 0.004*c2, 61, 541, e3), c4 = facets(wu, wv, 150, 543, e4);
        const double grain = fbm(u*64, v*64, 64, 5, 0.65, 581), broad = fbm(u*3, v*3, 3, 4, 0.5, 591), worn = smooth(-0.5, 0.5, fbm(u*4, v*4, 4, 3, 0.5, 601));
        double h = 0.085*hard + (0.030*lift - 0.055*lost)*show + 0.030*(f - 0.5)*(rnd(bed, block, 513) - 0.3);
        h += 0.070*c1 + (0.018 + 0.022*worn)*c2 + (0.006 + 0.010*worn)*c3 + 0.0035*c4;
        h -= 0.034*smooth(0.0010 + 0.0040*lift, 0.0, to_joint)*show*lift + 0.026*smooth(0.0032, 0.0, to_bed)*(1 - 0.7*hard)*(0.25 + 0.75*crack);
        h -= 0.008*smooth(0.05, 0.0, e2)*crack*worn;
        const double pit = fbm(u*22, v*22, 22, 6, 0.66, 583);
        h += 0.034*pit - 0.020*smooth(0.25, 0.6, pit);
        h += 0.060*broad + 0.0085*grain + 0.0010*rnd(x, y, 611);
        s.h[i] = h;
        C3 col = blend({0.170, 0.118, 0.084}, {0.330, 0.245, 0.175}, clamp01(0.10 + 0.75*rnd(bed, 11, 507) + 0.22*(lift - 0.5) + 0.25*fbm(u*2, v*30, 2, 3, 0.5, 621)));
        col = blend(col, {0.095, 0.080, 0.074}, 0.62*smooth(0.05, 0.65, broad + 0.35*grain + 0.25*c2)*(1 - 0.5*lost));
        col = blend(col, PALE, 0.35*lost + 0.22*smooth(0.12, 0.4, c3)*worn);                     // fresh breaks are paler
        col = blend(col, DUST, 0.80*std::max(show*lift*smooth(0.005, 0.0, to_joint), smooth(0.005, 0.0, to_bed)));
        s.c[i] = tone(col, 0.80 + 0.40*clamp01(0.5 + 0.8*grain));
        s.rough[i] = 0.80 + 0.14*clamp01(0.5 - grain);
    }
    write(s, out + "/rock", 0);
}

// ---------------------------------------------------------------- loose rock
// Boulders: a ball cut by fracture planes, chipped and worn, inside radius 1.
static void bake_boulders(const std::string& out) {
    std::vector<std::array<double, 3>> v{{0, 0, 1}, {0, 0, -1}, {1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}};
    std::vector<std::array<int, 3>> f{{0, 2, 4}, {0, 4, 3}, {0, 3, 5}, {0, 5, 2}, {1, 4, 2}, {1, 3, 4}, {1, 5, 3}, {1, 2, 5}};
    std::vector<std::vector<std::array<int, 3>>> levels;
    for (int level = 0; level < 5; ++level) {
        std::vector<std::array<int, 3>> g; std::vector<std::pair<std::pair<int, int>, int>> made;
        std::vector<std::vector<std::pair<int, int>>> mids(v.size());
        auto mid = [&](int a, int b) {
            if (a > b) std::swap(a, b);
            for (auto& m : mids[a]) if (m.first == b) return m.second;
            std::array<double, 3> p{v[a][0] + v[b][0], v[a][1] + v[b][1], v[a][2] + v[b][2]}; const double l = std::sqrt(p[0]*p[0] + p[1]*p[1] + p[2]*p[2]);
            for (double& q : p) q /= l;
            v.push_back(p); mids[a].push_back({b, static_cast<int>(v.size()) - 1}); return static_cast<int>(v.size()) - 1;
        };
        for (auto& t : f) { const int a = mid(t[0], t[1]), b = mid(t[1], t[2]), c = mid(t[2], t[0]); g.push_back({t[0], a, c}); g.push_back({a, t[1], b}); g.push_back({c, b, t[2]}); g.push_back({a, b, c}); }
        f = g;
        if (level >= 1) levels.push_back(f);
    }
    auto noise3 = [](double x, double y, double z, std::uint32_t s) { return (perlin(x + 0.7*z, y - 0.4*z, 0, s) + perlin(y + 0.6*x, z - 0.5*x, 0, s + 1) + perlin(z + 0.8*y, x - 0.3*y, 0, s + 2))/3; };
    std::vector<std::uint8_t> bytes; const int kinds = 8;
    auto put = [&](std::uint32_t q, int count) { for (int i = 0; i < count; ++i) bytes.push_back((q >> (8*i)) & 255); };
    put(kinds, 4); put(static_cast<std::uint32_t>(v.size()), 4); put(static_cast<std::uint32_t>(levels.size()), 4);
    // Each finer ball keeps the coarser one's vertices first, so one vertex list serves every level.
    for (auto& g : levels) { put(static_cast<std::uint32_t>(g.size()), 4); for (auto& t : g) for (int i : t) put(static_cast<std::uint32_t>(i), 2); }
    for (int k = 0; k < kinds; ++k) {
        std::mt19937 rng(900 + k); std::uniform_real_distribution<double> u(0, 1);
        struct Plane { double x, y, z, d; }; std::vector<Plane> planes;
        // A few big cleavage faces, many chips. Some rocks are slabs.
        const bool slab = k == 4 || k == 7;   // kinds 0-2 stay full enough to stand in for a ball
        const double tilt = 0.35*u(rng);
        for (int p = 0; p < 8 + k % 3*2; ++p) {
            double z = 2*u(rng) - 1, t = u(rng)*6.2832, w = std::sqrt(1 - z*z);
            planes.push_back({w*std::cos(t), w*std::sin(t), z, (k < 3 ? 0.66 : 0.54) + 0.26*u(rng)});
        }
        if (slab) { planes.push_back({std::sin(tilt), std::cos(tilt), 0, 0.36}); planes.push_back({-std::sin(tilt), -std::cos(tilt), 0, 0.40}); }
        for (int p = 0; p < 16; ++p) {
            double z = 2*u(rng) - 1, t = u(rng)*6.2832, w = std::sqrt(1 - z*z);
            planes.push_back({w*std::cos(t), w*std::sin(t), z, 0.80 + 0.17*u(rng)});
        }
        std::vector<double> radius(v.size()); double most = 0;
        for (std::size_t i = 0; i < v.size(); ++i) {
            const auto& d = v[i]; double r = 1.0, second = 1.0;
            const double wob = 0.022*noise3(d[0]*4, d[1]*4, d[2]*4, 930 + k*7) + 0.010*noise3(d[0]*11, d[1]*11, d[2]*11, 940 + k*7);
            for (const auto& p : planes) {
                const double c = p.x*d[0] + p.y*d[1] + p.z*d[2]; if (c < 0.05) continue;
                const double q = (p.d + wob)/c; if (q < r) { second = r; r = q; } else second = std::min(second, q);
            }
            // Worn edges: where two faces meet the ridge is rubbed down.
            r -= 0.014*smooth(0.035, 0.0, second - r)*(0.5 + noise3(d[0]*5, d[1]*5, d[2]*5, 945 + k*7));
            r += 0.012*noise3(d[0]*7, d[1]*7, d[2]*7, 950 + k*7) + 0.009*noise3(d[0]*17, d[1]*17, d[2]*17, 960 + k*7);
            radius[i] = r; most = std::max(most, r);
        }
        for (std::size_t i = 0; i < v.size(); ++i) for (int a = 0; a < 3; ++a)
            put(static_cast<std::uint32_t>(std::lround((v[i][a]*radius[i]/most*0.5 + 0.5)*65535)), 2);
    }
    save(out + "/boulders.bin", bytes);
    std::printf("boulders %d verts %zu faces %zu\n", kinds, v.size(), f.size());
}

int main(int argc, char** argv) {
    const std::string out = argc > 1 ? argv[1] : ".", only = argc > 2 ? argv[2] : "";
    if (only.empty() || only == "land") bake_landform(out);
    if (only.empty() || only == "gravel") bake_gravel(out);
    if (only.empty() || only == "sand") bake_sand(out);
    if (only.empty() || only == "rock") bake_rock(out);
    if (only.empty() || only == "boulders") bake_boulders(out);
}
