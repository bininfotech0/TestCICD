namespace TodoApi.Models;

public class Todo
{
    public int Id { get; set; }
    public string Title { get; set; } = string.Empty;
    public bool IsCompleted { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public class CreateTodoDto
{
    public string Title { get; set; } = string.Empty;
}

public class UpdateTodoDto
{
    public string Title { get; set; } = string.Empty;
    public bool IsCompleted { get; set; }
}
