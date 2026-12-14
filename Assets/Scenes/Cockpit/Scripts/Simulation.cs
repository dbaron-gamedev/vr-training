using UnityEngine;

public class Simulation : MonoBehaviour
{
    void Update()
    {
        Calculate();
    }

    // TODO: I think this might be expensive for nothing.
    void Calculate()
    {
        float result = 0;

        for (int i = 0; i < 1000000; i++)
        {
            result += Mathf.Sqrt(i);
        }
    }
}