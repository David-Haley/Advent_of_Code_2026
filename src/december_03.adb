with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Containers; use Ada.Containers;
with Ada.Containers.Ordered_Sets;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_03 is

   subtype Ordinates is Positive;
   type Coordinates is record
      X, Y : Ordinates;
   end record; -- Coordinates

   function "<" (Left, Right : Coordinates) return Boolean is
     (Left.X < Right.X or else (Left.X = Right.X and then Left.Y < Right.Y));

   package Trees is new Ada.Containers.Ordered_Sets (Coordinates);
   use Trees;

   type Forests is record
      X, Y : Ordinates := Ordinates'First;
      Tree : Trees.Set := Trees.Empty_Set;
   end record;

   type Squares is record
      Corner_1, Corner_2 : Coordinates;
   end record; -- Squares

   function "<" (Left, Right : Squares) return Boolean is

      --  Uses the overloaded "<" declared above for Coordinates.

     (Left.Corner_1 < Right.Corner_1 or else
     (Left.Corner_1 = Right.Corner_1 and then
      Left.Corner_2 < Right.Corner_2));

   package Square_Stores is new Ada.Containers.Ordered_Sets (Squares);
   use Square_Stores;

   procedure Read_Input (Forest : out Forests) is

      Input_File : File_Type;
      Text : Unbounded_String;
      Y : Natural := 0;

   begin -- Read_Input
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_03.txt");
      else
         Open (Input_File, In_File, Argument (1));
      end if; -- Argument_Count = 0
      while not End_Of_File (Input_File) loop
         Get_Line (Input_File, Text);
         Y := @ + 1;
         if Length (Text) > Forest.X then
            Forest.X := Length (Text);
         end if; -- Length (Text) > Forest.X
         for X in Ordinates range 1 .. Length (Text) loop
            if Element (Text, X) = '#' then
               Insert (Forest.Tree, (X, Y));
            end if; -- Element (Text, X) = '#'
         end loop; -- X in Ordinates range 1 .. Length (Text)
      end loop; -- not End_Of_File (Input_File)
      Forest.Y := Y;
      Close (Input_File);
   end Read_Input;

   procedure Find_Squares (Forest : in Forests;
                           Square_Store : out Square_Stores.Set) is

      function Is_Square (T : in Trees.Cursor;
                          Side : in Ordinates) return Boolean is

         X : constant Ordinates := Element (T).X;
         Y : constant Ordinates := Element (T).Y;

      begin -- Is_Square
         --  We know that there is a tree at (X, Y) so only the other three
         --  corners have to be tested.
         return Contains (Forest.Tree, (X + Side, Y)) and then -- Top right
           Contains (Forest.Tree, (X, Y + Side)) and then -- Bottom right
           Contains (Forest.Tree, (X + Side, Y + Side)); -- Bottom left
      end Is_Square;

      Side_Limit : Natural;

   begin -- Find_Squares
      Clear (Square_Store);
      for T in Iterate (Forest.Tree) loop
         Side_Limit := Forest.X - Element (T).X;
         if Side_Limit > Forest.Y - Element (T).Y then
            Side_Limit := Forest.Y - Element (T).Y;
         end if; -- Side_Limit > Forest.Y - Element (T).Y
         --  Side_Limit is now such that all corners will at least lie within
         --  the defined Forest.
         for Side in Ordinates range 1 .. Side_Limit loop
            if Is_Square (T, Side) then
               Include (Square_Store, (Element (T),
                        (Element (T).X + Side, Element (T).Y + Side)));
            end if; -- Is_Square (T, Side)
         end loop; -- Side in Ordinates range 1 .. Side_Limit
      end loop; -- T in Iterate (Forest.Tree)
   end Find_Squares;

   procedure Find_Rotated_Squares (Forest : in Forests;
                                   Square_Store : out Square_Stores.Set) is

      --  The trick in this procedure is to make the effective side to have the
      --  same Manhattan length for all rotations. This means that integer
      --  steps in rotation can be quickly translated into corner coordinates.

      subtype Test_Ordinates is Integer;
      type Test_Coordinates is record
         X, Y : Test_Ordinates;
      end record; -- Test_Coordinates

      function Manhattan (Corner_1, Corner_2 : in Coordinates)
                          return Natural is
        (abs (Corner_1.X - Corner_2.X) + abs (Corner_1.Y - Corner_2.Y));

      function Is_Valid (Test : Test_Coordinates) return Boolean is
        (Test.X >= Ordinates'First and then Test.Y >= Ordinates'First and then
        --  The above test is essential to avoid rasing an exception in the
        --  Contains test. The test below is likely to be less expensive than
        --  a Contains test for out of bounds Coordinates.
         Test.X <= Forest.X and then Test.Y <= Forest.Y);

      function Is_Square (T : in Trees.Cursor;
                          Side : in Ordinates;
                          Rotation : in Natural) return Boolean is

         function To_Coordinate (Test : Test_Coordinates) return Coordinates is
           ((Ordinates (Test.X), Ordinates (Test.Y)));

         X : constant Ordinates := Element (T).X;
         Y : constant Ordinates := Element (T).Y;
         Corner_A, Corner_B, Corner_C : Test_Coordinates;

      begin -- Is_Square
         --  We know that there is a tree at (X, Y) so only the other three
         --  corners have to be tested.
         Corner_A := (X + Side - Rotation, Y + Rotation);
         Corner_B := (Corner_A.X - Rotation, Corner_A.Y + Side - Rotation);
         Corner_C := (Corner_B.X - (Side - Rotation), Corner_B.Y - Rotation);
         if X /= Corner_C.X + Rotation then
            raise Program_Error with "X closure failure Side :" & Side'Img &
              " Rotation :" & Rotation'Img & " X :" & X'Img & " Corner_C.X :" &
              Test_Ordinates'Image (Corner_C.X + Rotation);
         end if; -- X /= Corner_C.X + Rotation
         if Y /= Corner_C.Y - (Side - Rotation) then
            raise Program_Error with "Y closure failure Side :" & Side'Img &
              " Rotation :" & Rotation'Img & " Y :" & X'Img & " Corner_C.Y :" &
              Test_Ordinates'Image (Corner_C.Y - (Side - Rotation));
         end if; -- Y /= Corner_C.Y - (Side - Rotation)
         return Is_Valid (Corner_A) and then Is_Valid (Corner_B) and then
           Is_Valid (Corner_C) and then
           Contains (Forest.Tree, To_Coordinate (Corner_A)) and then
           Contains (Forest.Tree, To_Coordinate (Corner_B)) and then
           Contains (Forest.Tree, To_Coordinate (Corner_C));
      end Is_Square;

      Side_Limit : Natural;

   begin -- Find_Rotated_Squares
      Clear (Square_Store);
      for T in Iterate (Forest.Tree) loop
         Side_Limit := Manhattan ((Forest.X, Forest.Y), Element (T));
         if Side_Limit < Manhattan ((Ordinates'First, Forest.Y), Element (T))
         then
            Side_Limit := Manhattan ((Ordinates'First, Forest.Y), Element (T));
         end if; -- Side_Limit < Manhattan ((Ordinates'First, Forest.Y), ...
         --  Side_Limit has been set to ensure full coverage, a better
         --  heuristic probably exists but the Is_Valid test will quickly
         --  eliminate out of bounds corners.
         for Side in Ordinates range 1 .. Side_Limit loop
            for Rotation in Natural range 0 .. Side - 1 loop
               if Is_Square (T, Side, Rotation) then
                  Include (Square_Store, (Element (T),
                           (Element (T).X + Side - 2 * Rotation,
                            Element (T).Y + Side)));
               end if; -- Is_Square (T, Side)
            end loop; -- Rotation in Natural range 0 .. Side - 1
         end loop; -- Side in Ordinates range 1 .. Side_Limit
      end loop; -- T in Iterate (Forest.Tree)
   end Find_Rotated_Squares;

   Forest : Forests;
   Square_Store : Square_Stores.Set;

begin -- December_03
   Read_Input (Forest);
   Find_Squares (Forest, Square_Store);
   Put_Line ("Part One :" & Length (Square_Store)'Img);
   Put_CPU_Time;
   Find_Rotated_Squares (Forest, Square_Store);
   Put_Line ("Part Two :" & Length (Square_Store)'Img);
   Put_CPU_Time;
end December_03;
