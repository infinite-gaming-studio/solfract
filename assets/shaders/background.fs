// 动态宇宙星空着色器 v2 by Gemini
// 特点:
// - 移除了v1中被用户反馈为“雪花”的快速随机粒子层
// - 增强了背景星云的细节和层次感
// - 为中层星星增加了自然的闪烁效果

extern number time;

// 一个简单的程序化随机函数，输入一个2D向量，返回一个0到1的伪随机数
float random(vec2 st) {
    return fract(sin(dot(st.xy, vec2(12.9898, 78.233))) * 43758.5453123);
}

// 2D Value Noise（值噪音）函数，用于生成更平滑的云状纹理
float noise(vec2 st) {
    vec2 i = floor(st);
    vec2 f = fract(st);

    // 获取四个角的随机值
    float a = random(i);
    float b = random(i + vec2(1.0, 0.0));
    float c = random(i + vec2(0.0, 1.0));
    float d = random(i + vec2(1.0, 1.0));

    // 使用 smoothstep 进行平滑插值
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.y * u.x;
}

vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
    // 将屏幕坐标转换为归一化的UV坐标 (0.0 to 1.0)
    vec2 uv = screen_coords.xy / love_ScreenSize.xy;
    
    // 根据屏幕长宽比修正uv坐标，防止拉伸
    uv.x *= love_ScreenSize.x / love_ScreenSize.y;

    // 初始化最终颜色为非常暗的蓝色
    vec3 final_color = vec3(0.01, 0.01, 0.05);

    // --- 第一层：更细腻的背景星云 ---
    vec2 motion_slow = vec2(time * 0.02);
    // 两层不同频率的噪音相乘，制造更丰富的云层细节
    float n1_a = noise((uv + motion_slow) * 1.5);
    float n1_b = noise((uv - motion_slow * 0.5) * 3.0);
    final_color += (n1_a * n1_b) * vec3(0.05, 0.05, 0.20);

    // --- 第二层：闪烁的亮星 ---
    vec2 motion_medium = vec2(time * 0.1, time * 0.05);
    float n2 = noise((uv + motion_medium) * 8.0);
    float stars = pow(n2, 12.0);
    
    // 闪烁效果: 使用另一层随时间变化的噪音来调节星星亮度
    float twinkle_noise = noise(uv * 10.0 + vec2(time * -0.3));
    float twinkle_factor = smoothstep(0.4, 0.8, twinkle_noise); // smoothstep让闪烁有明暗变化而不是纯粹开关
    
    stars *= twinkle_factor;
    
    final_color += stars * vec3(0.8, 0.8, 1.0);

    // 返回最终计算出的颜色
    return vec4(final_color, 1.0);
}
