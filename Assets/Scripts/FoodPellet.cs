using UnityEngine;

[RequireComponent(typeof(Collider2D))]
public sealed class FoodPellet : MonoBehaviour
{
    [SerializeField] private int growthValue = 1;
    [SerializeField] private float pulseAmount = 0.08f;
    [SerializeField] private float pulseSpeed = 3f;

    private Vector3 baseScale;

    private void Awake()
    {
        baseScale = transform.localScale;
        GetComponent<Collider2D>().isTrigger = true;
    }

    private void Update()
    {
        float pulse = 1f + Mathf.Sin(Time.time * pulseSpeed) * pulseAmount;
        transform.localScale = baseScale * pulse;
    }

    private void OnTriggerEnter2D(Collider2D other)
    {
        WormController worm = other.GetComponentInParent<WormController>();
        if (worm == null) return;

        for (int i = 0; i < growthValue; i++) worm.AddSegment();
        Destroy(gameObject);
    }
}
