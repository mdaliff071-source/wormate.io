using UnityEngine;

// Flat 2D polygon mesh used by every worm head and body segment.
[RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
public sealed class PolygonWormPart : MonoBehaviour
{
    private MeshFilter filter;
    private MeshRenderer meshRenderer;
    private Mesh outlineMesh;
    private Mesh fillMesh;
    private Material outlineMaterial;
    private Material fillMaterial;

    public void Build(bool head, Color tint)
    {
        filter = GetComponent<MeshFilter>();
        meshRenderer = GetComponent<MeshRenderer>();
        Shader shader = Shader.Find("Sprites/Default");
        if (shader == null) shader = Shader.Find("Unlit/Color");

        outlineMaterial = new Material(shader);
        outlineMaterial.color = new Color(0.035f, 0.055f, 0.075f, 1f);
        fillMaterial = new Material(shader);
        fillMaterial.color = tint;

        Vector2[] shape = head
            ? new Vector2[] {
                new Vector2(0f, 0.58f), new Vector2(0.34f, 0.48f),
                new Vector2(0.48f, 0.22f), new Vector2(0.43f, -0.20f),
                new Vector2(0.25f, -0.48f), new Vector2(0f, -0.56f),
                new Vector2(-0.25f, -0.48f), new Vector2(-0.43f, -0.20f),
                new Vector2(-0.48f, 0.22f), new Vector2(-0.34f, 0.48f)
            }
            : new Vector2[] {
                new Vector2(0f, 0.50f), new Vector2(0.34f, 0.36f),
                new Vector2(0.48f, 0f), new Vector2(0.34f, -0.36f),
                new Vector2(0f, -0.50f), new Vector2(-0.34f, -0.36f),
                new Vector2(-0.48f, 0f), new Vector2(-0.34f, 0.36f)
            };

        outlineMesh = MakeMesh(shape, 1.12f);
        fillMesh = MakeMesh(shape, 1f);
        filter.sharedMesh = outlineMesh;
        meshRenderer.sharedMaterial = outlineMaterial;
        meshRenderer.sortingOrder = head ? 2 : 0;

        GameObject fill = new GameObject("Polygon Fill");
        fill.transform.SetParent(transform, false);
        fill.transform.localPosition = new Vector3(0f, 0f, -0.015f);
        fill.transform.localScale = Vector3.one;
        fill.AddComponent<MeshFilter>().sharedMesh = fillMesh;
        MeshRenderer fillRenderer = fill.AddComponent<MeshRenderer>();
        fillRenderer.sharedMaterial = fillMaterial;
        fillRenderer.sortingOrder = head ? 3 : 1;
    }

    private Mesh MakeMesh(Vector2[] points, float scale)
    {
        Vector3[] vertices = new Vector3[points.Length + 1];
        vertices[0] = Vector3.zero;
        for (int i = 0; i < points.Length; i++)
            vertices[i + 1] = new Vector3(points[i].x * scale, points[i].y * scale, 0f);

        int[] triangles = new int[points.Length * 3];
        for (int i = 0; i < points.Length; i++)
        {
            triangles[i * 3] = 0;
            triangles[i * 3 + 1] = i + 1;
            triangles[i * 3 + 2] = (i + 1) % points.Length + 1;
        }

        Mesh mesh = new Mesh();
        mesh.name = "Worm Polygon";
        mesh.vertices = vertices;
        mesh.triangles = triangles;
        mesh.RecalculateBounds();
        mesh.RecalculateNormals();
        return mesh;
    }

    private void OnDestroy()
    {
        if (outlineMesh != null) Destroy(outlineMesh);
        if (fillMesh != null) Destroy(fillMesh);
        if (outlineMaterial != null) Destroy(outlineMaterial);
        if (fillMaterial != null) Destroy(fillMaterial);
    }
}