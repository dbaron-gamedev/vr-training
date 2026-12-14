Shader "Custom/RetroCRT"
{
    Properties
    {
        _Iterations ("Processing Iterations", Range(1, 1024)) = 16
        _ScanlineStrength ("Scanline Strength", Range(0, 1)) = 0.2
        _ScanlineDensity ("Scanline Density", Float) = 600
        _NoiseStrength ("Noise Strength", Range(0, 1)) = 0.1
        _ColorLevels ("Color Levels", Range(2, 256)) = 32
        _ChromaticAberration ("Chromatic Aberration", Range(0, 0.02)) = 0.003
        _VignetteStrength ("Vignette Strength", Range(0, 2)) = 0.8
        _SignalBleed ("Signal Bleed", Range(0, 1)) = 0.02
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" }

        Pass
        {
            Name "RetroCRT"

            ZWrite Off
            ZTest Always
            Cull Off

            HLSLPROGRAM

            #pragma vertex Vert
            #pragma fragment Frag
            #pragma target 4.5

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.core/Runtime/Utilities/Blit.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float _Iterations;
                float _ScanlineStrength;
                float _ScanlineDensity;
                float _NoiseStrength;
                float _ColorLevels;
                float _ChromaticAberration;
                float _VignetteStrength;
                float _SignalBleed;
            CBUFFER_END

            half4 Frag(Varyings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);

                float2 uv = input.texcoord;

                // ----------------------------------------
                // Chromatic aberration
                // ----------------------------------------

                float2 shift = float2(
                    _ChromaticAberration, 0.0
                );

                float3 col;

                col.r = SAMPLE_TEXTURE2D_X(
                    _BlitTexture,
                    sampler_LinearClamp,
                    uv + shift
                ).r;

                col.g = SAMPLE_TEXTURE2D_X(
                    _BlitTexture,
                    sampler_LinearClamp,
                    uv
                ).g;

                col.b = SAMPLE_TEXTURE2D_X(
                    _BlitTexture,
                    sampler_LinearClamp,
                    uv - shift
                ).b;

                // ----------------------------------------
                // Analog signal processing
                // Deliberately expensive GPU operations
                // ----------------------------------------

                float2 p = uv * 20.0;

                float noiseValue = 0.0;

                float3 accumulatedColor = float3(
                    0.0, 0.0, 0.0
                );

                int iterationCount = max(
                    1, (int)_Iterations
                );

                [loop]
                for (int i = 0; i < iterationCount; i++)
                {
                    float t = _Time.y + (float)i * 0.017;

                    // Trigonometric calculations.
                    p.x += sin(p.y * 2.3 + t);
                    p.y += cos(p.x * 3.7 - t);

                    // Generate new texture coordinates.
                    float2 sampleUV = frac(
                        uv + p * 0.01
                    );

                    // Sample the camera color buffer.
                    float3 sampledColor =
                        SAMPLE_TEXTURE2D_X_LOD(
                            _BlitTexture,
                            sampler_LinearClamp,
                            sampleUV,
                            0
                        ).rgb;

                    // Accumulate sampled colors.
                    accumulatedColor += sampledColor;

                    // Introduce a dependency between
                    // successive texture samples.
                    p += sampledColor.rg * 0.1;

                    // Generate procedural signal noise.
                    noiseValue += sin(p.x * p.y)
                                * cos(length(p) + t);
                }

                // Normalize accumulated results.
                noiseValue /= (float)iterationCount;
                accumulatedColor /= (float)iterationCount;

                // Apply analog signal interference.
                col += noiseValue * _NoiseStrength;

                // Apply subtle color bleeding.
                col += accumulatedColor * _SignalBleed;

                // ----------------------------------------
                // CRT scanlines
                // ----------------------------------------

                float lines = sin(
                    uv.y * _ScanlineDensity * 6.283185
                );

                lines = lines * 0.5 + 0.5;

                col *= 1.0 - lines * _ScanlineStrength;

                // ----------------------------------------
                // Retro color quantization
                // ----------------------------------------

                col = floor(
                    saturate(col) * _ColorLevels
                ) / _ColorLevels;

                // ----------------------------------------
                // Screen vignette
                // ----------------------------------------

                float2 centered = uv * 2.0 - 1.0;

                float vignette = saturate(
                    1.0 - dot(centered, centered)
                    * _VignetteStrength * 0.5
                );

                col *= vignette;

                // Final fragment color.
                return half4(saturate(col), 1.0);
            }

            ENDHLSL
        }
    }
}